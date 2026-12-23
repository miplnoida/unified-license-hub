import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Retry a failed entry in notification_dispatch_log.
//
// Body: { log_id: string }
// - Loads the log row + its stored payload.subject / payload.body (or recomputes from the event config).
// - Re-invokes send-notification for email channel.
// - In-app retries simply re-insert the notification row.
// - Caller must be a super_admin/admin (RLS on dispatch log limits writes).

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { renderBrandedEmail, stripUnresolvedTemplateTokens } from "../_shared/email-layout.ts";
import { loadEmailBranding, detailsFromVars } from "../_shared/email-branding.ts";
import { requireUserPermission } from "../_shared/authz.ts";
import { retryMustBeWithheld } from "../_shared/qa-suppression.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  // x-triggered-by is sent by the Channel Health screen; without it here the browser blocks the call.
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-triggered-by",
};

function render(tpl: string | null | undefined, vars: Record<string, any>): string {
  if (!tpl) return "";
  return tpl.replace(/\{\{\s*([\w.]+)\s*\}\}/g, (_, k) => {
    const v = vars[k];
    return v === undefined || v === null ? "" : String(v);
  });
}

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  const __authzGate = await requireUserPermission(req, "notification_management", "dispatch");
  if (!__authzGate.ok) return __authzGate.response;
  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const admin = createClient(supabaseUrl, serviceKey);

    // Require an authenticated admin caller
    // Identity comes from the gate's verified token claims. A second
    // auth.getUser() round-trip can fail with "session not found" after a
    // refresh-token rotation and would surface as a bogus 401.
    const user = { id: __authzGate.userId };
    const { data: isAdmin } = await admin.rpc("has_role", { _user_id: user.id, _role: "admin" });
    const { data: isSuper } = await admin.rpc("has_role", { _user_id: user.id, _role: "super_admin" });
    if (!isAdmin && !isSuper) {
      return new Response(JSON.stringify({ ok: false, error: "forbidden" }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { log_id } = await req.json();
    if (!log_id) {
      return new Response(JSON.stringify({ ok: false, error: "log_id required" }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { data: row, error } = await admin
      .from("notification_dispatch_log")
      .select("*")
      .eq("id", log_id)
      .maybeSingle();
    if (error || !row) {
      return new Response(JSON.stringify({ ok: false, error: "log entry not found" }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // E3-N7: a QA-originated email row is never resent externally; refuse before
    // anything is rendered, audited as a resend, or marked processing.
    if (await retryMustBeWithheld(admin, row)) {
      await admin.from("notification_dispatch_log").update({
        status: "skipped", error: "qa_suppressed", poisoned: false, next_attempt_at: null, last_attempt_at: new Date().toISOString(),
      }).eq("id", log_id);
      return new Response(JSON.stringify({ ok: false, error: "qa_suppressed" }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // The stored subject/rendered_content is the immutable record of what was
    // (or would have been) sent. Retries MUST reuse it; only rows that never had
    // content rendered fall back to the current template.
    const { data: cfg } = await admin
      .from("notification_event_configs")
      .select("*")
      .eq("event_key", row.event_key)
      .maybeSingle();
    const vars = (row.payload?.vars as Record<string, any>) || {};
    const subject = row.subject
      || stripUnresolvedTemplateTokens(render(cfg?.email_subject_template, vars) || render(cfg?.title_template, vars) || row.event_key);
    const body = row.rendered_content
      || stripUnresolvedTemplateTokens(render(cfg?.email_body_template, vars) || render(cfg?.message_template, vars) || "");

    // Immutable audit trail for the retry itself (admin-triggered vs sweep).
    const adminTriggered = Boolean((await req.headers.get("x-triggered-by")) === "admin");
    await admin.rpc("log_notification_audit", {
      _action: adminTriggered ? "NOTIFICATION_RESENT_BY_ADMIN" : "NOTIFICATION_RETRIED",
      _notification_ids: row.notification_id ? [row.notification_id] : [],
      _metadata: { dispatch_log_id: log_id, event_key: row.event_key, channel: row.channel },
    });


    if (row.channel === "email") {
      const to = row.recipient_email;
      if (!to) {
        await admin.from("notification_dispatch_log").update({
          status: "skipped", error: "no_email_on_retry", last_attempt_at: new Date().toISOString(),
        }).eq("id", log_id);
        return new Response(JSON.stringify({ ok: false, error: "no_email_on_retry" }), {
          status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      const branding = await loadEmailBranding(admin);
      const html = renderBrandedEmail({
        appName: String(vars.app_name || branding.appName),
        logoUrl: branding.logoUrl,
        tagline: branding.tagline,
        brandColor: branding.brandColor,
        heading: subject,
        paragraphs: body ? body.split(/\n{2,}/) : [],
        details: detailsFromVars(vars as Record<string, unknown>),
        ctaUrl: typeof vars.cta_url === 'string' ? vars.cta_url : '',
        ctaLabel: typeof vars.cta_label === 'string' ? vars.cta_label : 'Open Portal',
        supportEmail: typeof vars.support_email === 'string' && vars.support_email ? vars.support_email : branding.supportEmail,
        supportPhone: branding.supportPhone,
        footerText: branding.footerText || undefined,
      });
      // An operator-initiated resend clears the poison flag so the row can be
      // re-attempted, and marks it processing for the duration of the send.
      await admin.from("notification_dispatch_log").update({
        status: "processing",
        poisoned: false,
        next_attempt_at: null,
        last_attempt_at: new Date().toISOString(),
      }).eq("id", log_id);
      const { data: sendRes, error: sendErr } = await admin.functions.invoke("send-notification", {
        body: { type: "email", to, subject, body, html, dispatch_log_id: log_id },
      });
      return new Response(JSON.stringify({ ok: !sendErr, result: sendRes }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    } else if (row.channel === "in_app" && row.recipient_user_id) {
      // Same rule as email: the stored wording is the record of what was sent; reuse it.
      const message = row.rendered_content || render(cfg?.message_template, vars) || "";
      const { data: created, error: insErr } = await admin.from("notifications").insert({
        user_id: row.recipient_user_id,
        title: row.subject || render(cfg?.title_template, vars) || row.event_key,
        message,
        preview: message.replace(/\s+/g, " ").trim().slice(0, 160),
        type: cfg?.notification_type || "info",
        entity_type: row.entity_type,
        entity_id: row.entity_id,
        event_key: row.event_key,
        channel: "in_app",
        status: "unread",
        delivery_status: "delivered",
      }).select("id").maybeSingle();
      if (insErr) {
        await admin.from("notification_dispatch_log").update({
          status: "failed",
          error: insErr.message.slice(0, 500),
          error_details: { message: insErr.message.slice(0, 500), channel: "in_app" },
          failed_at: new Date().toISOString(),
          last_attempt_at: new Date().toISOString(),
        }).eq("id", log_id);
        console.error("notification-retry in-app insert failed", insErr.message);
        return new Response(JSON.stringify({ ok: false, error: "in_app_failed" }), {
          status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      await admin.from("notification_dispatch_log").update({
        status: "delivered",
        notification_id: created?.id || row.notification_id || null,
        sent_at: new Date().toISOString(),
        delivered_at: new Date().toISOString(),
        last_attempt_at: new Date().toISOString(),
        error: null,
      }).eq("id", log_id);
      return new Response(JSON.stringify({ ok: true }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify({ ok: false, error: "unsupported channel" }), {
      status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (e: any) {
    console.error("notification-retry fatal", e?.message || e);
    return new Response(JSON.stringify({ ok: false, error: "retry_failed" }), {
      status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
