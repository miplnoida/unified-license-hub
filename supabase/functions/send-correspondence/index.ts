import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Send correspondence: render template with source-record context, log dispatch,
// and create an in-app notification for the recipient. Actual email delivery is
// deferred to the existing notification/email pipeline.
//
// Body:
// {
//   template_id?: string,               // optional; if omitted, subject+body required
//   subject?: string,                   // override template subject
//   body?: string,                      // override template body
//   channel?: 'email'|'sms'|'letter',   // default template.channel or 'email'
//   source_type: string,                // application|enforcement|complaint|fp_assessment|return|licensee
//   source_id: string,
//   recipient_user_id?: string,
//   recipient_email?: string,
//   recipient_name?: string,
//   recipient_phone?: string,
//   context?: Record<string, any>       // additional tokens
// }
//
// Returns: { ok: true, dispatch_id }.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { requireUserPermission } from "../_shared/authz.ts";
import { originHoldCode, resolveEmailOrigin } from "../_shared/qa-suppression.ts";

function render(tpl: string | null | undefined, vars: Record<string, any>): string {
  if (!tpl) return "";
  return tpl.replace(/\{\{\s*([\w.]+)\s*\}\}/g, (_, k) => {
    const parts = String(k).split(".");
    let v: any = vars;
    for (const p of parts) v = v == null ? v : v[p];
    return v == null ? "" : String(v);
  });
}

async function loadSource(admin: any, source_type: string, source_id: string) {
  const table =
    source_type === "application" ? "applications"
    : source_type === "enforcement" ? "enforcement_actions"
    : source_type === "complaint" ? "complaints"
    : source_type === "fp_assessment" ? "fp_assessments"
    : source_type === "return" ? "returns_filed"
    : source_type === "licensee" ? "licensees"
    : null;
  if (!table) return null;
  const { data } = await admin.from(table).select("*").eq("id", source_id).maybeSingle();
  return data || null;
}

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  const pre = handleCorsPreflight(req);
  if (pre) return pre;

  const __authzGate = await requireUserPermission(req, "correspondence_management", "dispatch");
  if (!__authzGate.ok) return __authzGate.response;
  const cors = buildCorsHeaders(req);

  try {
    const authHeader = req.headers.get("Authorization") || "";
    const jwt = authHeader.replace(/^Bearer\s+/i, "");
    if (!jwt) {
      return new Response(JSON.stringify({ error: "unauthenticated" }), { status: 401, headers: { ...cors, "Content-Type": "application/json" } });
    }

    const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
    const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;
    const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    // Identity comes from the gate's verified token claims. A second
    // auth.getUser() round-trip can fail with "session not found" after a
    // refresh-token rotation and would surface as a bogus 401.
    const userId = __authzGate.userId;

    const admin = createClient(SUPABASE_URL, SERVICE);

    const body = await req.json().catch(() => ({}));
    const {
      template_id,
      subject: overrideSubject,
      body: overrideBody,
      channel: overrideChannel,
      source_type,
      source_id,
      recipient_user_id,
      recipient_email,
      recipient_name,
      recipient_phone,
      context = {},
    } = body || {};

    if (!source_type || !source_id) {
      return new Response(JSON.stringify({ ok: false, error: "source_type and source_id are required" }), { status: 200, headers: { ...cors, "Content-Type": "application/json" } });
    }

    // S9a (DEF-E3-84): the sender must be able to read the source record under
    // their own access rules. The service-role read below is kept only for
    // template values, after this check has passed.
    {
      const srcTable =
        source_type === "application" ? "applications"
        : source_type === "enforcement" ? "enforcement_actions"
        : source_type === "complaint" ? "complaints"
        : source_type === "fp_assessment" ? "fp_assessments"
        : source_type === "return" ? "returns_filed"
        : source_type === "licensee" ? "licensees"
        : null;
      if (!srcTable) {
        return new Response(JSON.stringify({ ok: false, error: "Unsupported source type" }), { status: 200, headers: { ...cors, "Content-Type": "application/json" } });
      }
      const { data: visible, error: visErr } = await __authzGate.authClient.from(srcTable).select("id").eq("id", source_id).maybeSingle();
      if (visErr || !visible) {
        return new Response(JSON.stringify({ ok: false, error: "You do not have access to this record", code: "SOURCE_FORBIDDEN" }), { status: 403, headers: { ...cors, "Content-Type": "application/json" } });
      }
    }

    // S9b (DEF-E3-84): recipient binding. The recipient must belong to the source record:
    // its applicant / owner, a current member of its institution, or a participant of one of
    // its correspondence threads. A free-typed address must equal the address of such a person.
    // Exception: a Super Administrator may send to another address with a written reason; it is audited.
    {
      const rec: any = await loadSource(admin, source_type, source_id);
      const userIds = new Set<string>();
      for (const k of ["user_id", "applicant_id", "complainant_user_id", "submitted_by", "created_by"]) if (rec?.[k]) userIds.add(String(rec[k]));
      const entityId = source_type === "licensee" ? source_id : (rec?.licensee_id || rec?.entity_id || null);
      if (entityId) {
        const { data: members } = await admin.from("entity_user_access").select("user_id").eq("entity_id", entityId).eq("is_active", true);
        for (const m of members || []) userIds.add(String((m as any).user_id));
      }
      const { data: threads } = await admin.from("correspondence_threads").select("id").eq("source_type", source_type).eq("source_id", source_id);
      if ((threads || []).length) {
        const { data: parts } = await admin.from("correspondence_thread_participants").select("user_id").in("thread_id", (threads || []).map((t: any) => t.id));
        for (const p of parts || []) if ((p as any).user_id) userIds.add(String((p as any).user_id));
      }
      const { data: profs } = userIds.size ? await admin.from("profiles").select("id, email").in("id", [...userIds]) : { data: [] as any[] };
      const allowedEmails = new Set((profs || []).map((p: any) => String(p.email || "").trim().toLowerCase()).filter(Boolean));
      for (const k of ["email", "contact_email", "complainant_email"]) if (rec?.[k]) allowedEmails.add(String(rec[k]).trim().toLowerCase());
      const bound = (!recipient_user_id || userIds.has(String(recipient_user_id)))
        && (!recipient_email || allowedEmails.has(String(recipient_email).trim().toLowerCase()))
        && !!(recipient_user_id || recipient_email);
      if (!bound) {
        const reason = typeof context?.recipient_exception_reason === "string" ? context.recipient_exception_reason.trim() : "";
        const { data: isSuper } = await admin.rpc("is_super_admin", { _user_id: userId });
        if (isSuper !== true || reason.length < 10) {
          return new Response(JSON.stringify({ ok: false, error: "The recipient is not connected to this record", code: "RECIPIENT_NOT_BOUND" }), { status: 403, headers: { ...cors, "Content-Type": "application/json" } });
        }
        await admin.from("audit_logs").insert({ user_id: userId, action: "correspondence.recipient_exception", entity_type: source_type, entity_id: String(source_id), new_value: { recipient_user_id: recipient_user_id || null, recipient_email: recipient_email || null, reason } });
      }
    }

    let template: any = null;
    if (template_id) {
      const { data } = await admin.from("correspondence_templates").select("*").eq("id", template_id).maybeSingle();
      template = data;
    }
    const subject = overrideSubject ?? template?.subject ?? "";
    const rawBody = overrideBody ?? template?.body ?? "";
    if (!rawBody) {
      return new Response(JSON.stringify({ ok: false, error: "no body or template" }), { status: 200, headers: { ...cors, "Content-Type": "application/json" } });
    }
    const channel = overrideChannel || template?.channel || "email";

    const record = await loadSource(admin, source_type, source_id);
    const vars = {
      ...(record || {}),
      recipient_name: recipient_name || "",
      recipient_email: recipient_email || "",
      today: new Date().toISOString().slice(0, 10),
      source_type,
      source_id,
      ...context,
    };
    const renderedSubject = render(subject, vars);
    const renderedBody = render(rawBody, vars);

    let resolvedEmail = recipient_email || null;
    let resolvedName = recipient_name || null;
    if (recipient_user_id && (!resolvedEmail || !resolvedName)) {
      const { data: prof } = await admin
        .from("profiles")
        .select("email, full_name")
        .eq("id", recipient_user_id)
        .maybeSingle();
      if (prof) {
        resolvedEmail = resolvedEmail || (prof as any).email;
        resolvedName = resolvedName || (prof as any).full_name;
      }
    }

    // E4-B1 (DEF-E3-84): the same origin decision as every other sender. A dispatch
    // that is not of confirmed genuine origin is recorded as held, never as sent.
    const origin = await resolveEmailOrigin(admin, {
      to: resolvedEmail,
      actorUserId: userId,
      entityType: source_type,
      entityId: source_id,
      payload: { recipient_user_id: recipient_user_id || null },
    });
    const holdCode = originHoldCode(origin);

    const { data: dispatch, error: insErr } = await admin
      .from("correspondence_dispatches")
      .insert({
        template_id: template?.id || null,
        source_type,
        source_id,
        recipient_user_id: recipient_user_id || null,
        recipient_email: resolvedEmail,
        recipient_phone: recipient_phone || null,
        recipient_name: resolvedName,
        channel,
        subject: renderedSubject,
        body: renderedBody,
        status: holdCode ? "held" : "sent",
        error_message: holdCode ? `${holdCode}: ${origin.reason}` : null,
        sent_by: userId,
        sent_at: holdCode ? null : new Date().toISOString(),
      })
      .select("id")
      .single();

    if (insErr) {
      return new Response(JSON.stringify({ ok: false, error: insErr.message }), { status: 200, headers: { ...cors, "Content-Type": "application/json" } });
    }

    // In-app notification for the recipient (if we know a user id)
    if (recipient_user_id) {
      await admin.from("notifications").insert({
        user_id: recipient_user_id,
        title: renderedSubject || "New correspondence",
        message: renderedBody.slice(0, 500),
        type: "correspondence",
        channel: "in_app",
        entity_type: source_type,
        entity_id: source_id,
      });
    }

    return new Response(JSON.stringify({ ok: true, dispatch_id: dispatch.id, held: !!holdCode, hold_reason: holdCode }), {
      status: 200,
      headers: { ...cors, "Content-Type": "application/json" },
    });
  } catch (e: any) {
    console.error("send-correspondence error", e?.message);
    return new Response(JSON.stringify({ ok: false, error: e?.message || "unknown" }), {
      status: 200,
      headers: { ...cors, "Content-Type": "application/json" },
    });
  }
});
