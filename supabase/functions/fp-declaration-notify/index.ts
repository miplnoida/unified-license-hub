import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// fp-declaration-notify (DS-1)
// Sends the Fit & Proper declaration invitation or reminder email for a stored
// invitation. The caller needs fit_and_proper.edit and must be able to read the
// invitation. Recipient and wording come from the stored record, each invitation
// is emailed at most once, and QA-origin mail is held exactly as elsewhere.
import { z } from "npm:zod@3";
import { buildCorsHeaders, handleCorsPreflight, isOriginAllowed } from "../_shared/cors.ts";
import { requireUserPermission } from "../_shared/authz.ts";
import { originHoldCode, resolveEmailOrigin } from "../_shared/qa-suppression.ts";
import { loadEmailDeliveryConfig, sendEmailWithFallback } from "../_shared/email-provider.ts";
import { logIntegration } from "../_shared/integration-log.ts";
import { buildDeclarationEmail, invitationSendDecision, isRawToken, portalBase } from "./decision.ts";

const Body = z.object({
  raw_token: z.string().refine(isRawToken, "invalid token"),
  kind: z.enum(["invite", "reminder"]),
});

async function sha256hex(value: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  const pre = handleCorsPreflight(req);
  if (pre) return pre;
  const cors = buildCorsHeaders(req);
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

  const gate = await requireUserPermission(req, "fit_and_proper", "edit");
  if (!gate.ok) return gate.response;
  const admin = gate.adminClient;

  try {
    const parsed = Body.safeParse(await req.json().catch(() => null));
    if (!parsed.success) return json({ success: false, error: parsed.error.flatten().fieldErrors }, 400);
    const { raw_token, kind } = parsed.data;

    // The link token binds the request to exactly one stored invitation.
    const tokenHash = await sha256hex(raw_token);
    const { data: inv, error: invErr } = await admin
      .from("declaration_invitations")
      .select("id, individual_id, assessment_id, token_hash, status, expires_at, submitted_at, sent_at, recipient_email")
      .eq("token_hash", tokenHash)
      .maybeSingle();
    if (invErr) return json({ success: false, code: "lookup_failed" }, 500);

    // Invitation authority: the caller's own session must be able to read it.
    let callerCanRead = false;
    if (inv) {
      const { data: own, error: ownErr } = await gate.authClient
        .from("declaration_invitations").select("id").eq("id", inv.id).maybeSingle();
      callerCanRead = !ownErr && own?.id === inv.id;
    }

    let individual: { full_name?: string | null; email?: string | null } | null = null;
    if (inv && callerCanRead) {
      const { data } = await admin.from("fp_individuals").select("full_name, email").eq("id", inv.individual_id).maybeSingle();
      individual = data ?? null;
    }

    const decision = invitationSendDecision({
      invitation: inv ?? null, callerCanRead, individualEmail: individual?.email, now: new Date(),
    });
    if (!decision.ok) return json({ success: false, code: decision.code }, decision.status);

    const origin = req.headers.get("origin");
    const base = portalBase(Deno.env.get("APP_BASE_URL"), origin, !!origin && isOriginAllowed(origin));
    if (!base) return json({ success: false, code: "portal_address_unavailable" }, 422);

    // QA suppression is decided before anything is claimed or sent.
    const originDecision = await resolveEmailOrigin(admin, {
      to: decision.recipient, actorUserId: gate.userId, entityType: "fp_assessment", entityId: inv!.assessment_id,
    });
    const hold = originHoldCode(originDecision);
    if (hold) return json({ success: false, skipped: hold, reason: originDecision.reason });

    // Duplicate guard: only one request can claim an unsent invitation.
    const claimedAt = new Date().toISOString();
    const { data: claimed, error: claimErr } = await admin
      .from("declaration_invitations")
      .update({ sent_at: claimedAt })
      .eq("id", inv!.id).is("sent_at", null)
      .select("id");
    if (claimErr) return json({ success: false, code: "claim_failed" }, 500);
    if (!claimed || claimed.length !== 1) return json({ success: false, code: "already_sent" }, 409);

    // Entity name, resolved server-side.
    let entityName: string | null = null;
    const { data: assessment } = await admin.from("fp_assessments").select("licensee_id, role_id").eq("id", inv!.assessment_id).maybeSingle();
    let licenseeId: string | null = assessment?.licensee_id ?? null;
    if (!licenseeId && assessment?.role_id) {
      const { data: role } = await admin.from("fp_individual_roles").select("licensee_id").eq("id", assessment.role_id).maybeSingle();
      licenseeId = role?.licensee_id ?? null;
    }
    if (licenseeId) {
      const { data: lic } = await admin.from("licensees").select("name").eq("id", licenseeId).maybeSingle();
      entityName = lic?.name ?? null;
    }

    const mail = buildDeclarationEmail({ kind, individualName: individual?.full_name, entityName, link: `${base}/declaration/${raw_token}` });
    const started = Date.now();
    let success = false;
    let errorMessage: string | null = null;
    try {
      const config = await loadEmailDeliveryConfig(admin);
      const result = await sendEmailWithFallback(config, {
        to: decision.recipient, subject: mail.subject, text: mail.text, html: mail.html, origin: originDecision,
      });
      success = result.success === true;
      if (!success) errorMessage = (result as { error?: string }).error ?? "delivery_failed";
    } catch (e) {
      errorMessage = e instanceof Error ? e.message : "delivery_failed";
    }

    if (success) {
      await admin.from("declaration_invitations").update({ status: "SENT" }).eq("id", inv!.id).eq("status", "PENDING");
    } else {
      // Nothing left the system: release the claim so an authorised retry is possible.
      await admin.from("declaration_invitations").update({ sent_at: null }).eq("id", inv!.id).eq("sent_at", claimedAt);
    }
    await logIntegration(admin, {
      direction: "outbound", integrationKey: "email.fp-declaration-notify", status: success ? "success" : "failure",
      entityType: "fp_assessment", entityId: inv!.assessment_id, error: success ? null : errorMessage, durationMs: Date.now() - started,
    });
    return json(success ? { success: true } : { success: false, email_delivery_failed: true });
  } catch (_e) {
    return json({ success: false, code: "internal_error" }, 500);
  }
});
