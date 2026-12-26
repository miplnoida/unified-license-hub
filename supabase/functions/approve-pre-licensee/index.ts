import { withSecondFactor } from "../_shared/secondFactorGate.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { requireUserPermission } from "../_shared/authz.ts";
import { requireWorkerInvocationAsync } from "../_shared/workerAuth.ts";
import { internalInvokeHeaders } from "../_shared/notification-dispatch.ts";
import {
  PRIMARY_STATUS_UNAVAILABLE,
  PRIMARY_USER_REQUIRED_ENTITY_TYPE,
  PRIMARY_USER_REQUIRED_EVENT,
  primaryUserNoticeDecision,
  primaryUserNoticePayload,
} from "./primaryUserNotice.ts";


/**
 * Edge function: approve-pre-licensee (post-approval provisioning ONLY)
 *
 * Workflow ownership:
 * - All DB state for final approval (application status, license, licensee, workflow
 *   instance, approval action, audit, notification) is performed atomically by the
 *   Postgres RPC `perform_final_workflow_approval`, which validates the actor,
 *   step, allowed_actions, and last-step position.
 * - This function does NOT perform any approval state mutation. It is invoked by
 *   `perform-workflow-action` AFTER `perform_final_workflow_approval` has already
 *   committed the approval. It bootstraps the supervisory profile, generates the
 *   licence certificate and reports whether the institution still needs a Primary User.
 *
 * It never creates or converts a portal user: staff create the Primary User from the
 * admin panel (create-web-user). A missing Primary User is raised once per licence as
 * `license.primary_user_required`. Renewals raise nothing.
 */

function jsonResponse(req: Request, status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...buildCorsHeaders(req), "Content-Type": "application/json" },
  });
}

function errorResponse(req: Request, status: number, error: string, code: string) {
  return jsonResponse(req, status, { error, code });
}

export async function handler(req: Request): Promise<Response> {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  // F4-B (GAP-F4-08): provisioning is also driven by the licensing provisioning
  // outbox worker, which authenticates with service-role / worker credentials
  // instead of a staff session. Either gate is acceptable; nothing else changes.
  const workerGate = await requireWorkerInvocationAsync(req, "approve-pre-licensee");
  let __authzGate: Awaited<ReturnType<typeof requireUserPermission>> | null = null;
  if (!workerGate.ok) {
    __authzGate = await requireUserPermission(req, "registration_management", "approve");
    if (!__authzGate.ok) return __authzGate.response;
  }
  try {
    const authHeader = req.headers.get("authorization");
    if (!authHeader) return errorResponse(req, 401, "Missing authorization header", "UNAUTHORIZED");

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    // Identity comes from the gate's cryptographically verified token claims.
    // Never re-derive it via auth.getUser(): that round-trip fails with
    // "session not found" after a refresh-token rotation even though the
    // bearer token is valid, which surfaced as a bogus 401 on approvals.
    const caller = __authzGate && __authzGate.ok
      ? { id: __authzGate.userId, email: __authzGate.email }
      : { id: null as string | null, email: null as string | null };

    const admin = createClient(supabaseUrl, serviceKey);

    // Human callers must be internal staff to invoke provisioning. Worker
    // invocations are already restricted to service-role credentials.
    if (caller.id) {
      const { data: callerRole } = await admin.rpc("get_user_role", { _user_id: caller.id });
      const internal = ["super_admin", "admin", "supervisor", "licensing_officer"];
      if (!callerRole || !internal.includes(callerRole as string)) {
        return errorResponse(req, 403, "Insufficient permissions", "FORBIDDEN");
      }
    }


    let body: any;
    try { body = await req.json(); } catch { body = {}; }

    const application_id: string | undefined = body.application_id;
    if (!application_id) return errorResponse(req, 400, "application_id is required", "BAD_REQUEST");

    // This service reads with full rights: a signed-in caller must be within reach of this application.
    if (caller.id) {
      const { data: within, error: withinErr } = await admin.rpc("application_within_any_responsibility", { _user: caller.id, _application_id: application_id });
      if (withinErr || within !== true) return errorResponse(req, 403, "Application is outside your responsibility.", "APPLICATION_OUT_OF_SCOPE");
    }

    // The RPC must already have committed the approval. Verify state from DB —
    // this prevents anyone from invoking provisioning on a non-approved app to
    // bypass workflow.
    const { data: app, error: appErr } = await admin
      .from("applications")
      .select("id, applicant_id, application_number, status, license_type, data")
      .eq("id", application_id)
      .single();
    if (appErr || !app) return errorResponse(req, 404, "Application not found", "NOT_FOUND");

    if (app.status !== "approved") {
      return errorResponse(req, 409, "Application is not approved — nothing to provision", "NOT_APPROVED");
    }

    const appData = (app.data ?? {}) as Record<string, any>;
    const isRenewal = appData.is_renewal === true && !!appData.renewal_of_license_id;

    // Renewal: resolve the existing license/licensee; no new entity and no Primary User notice.
    if (isRenewal) {
      const { data: rLicense } = await admin
        .from("licenses")
        .select("id, license_number, valid_from, valid_until, holder_id")
        .eq("id", appData.renewal_of_license_id)
        .maybeSingle();
      if (!rLicense) return errorResponse(req, 409, "Original license not found for renewal", "RENEWAL_LICENSE_MISSING");

      let { data: rLicensee } = await admin
        .from("licensees")
        .select("id, name")
        .eq("license_id", rLicense.id)
        .maybeSingle();
      if (!rLicensee && (rLicense as { holder_id?: string | null }).holder_id) {
        const byHolder = await admin
          .from("licensees")
          .select("id, name")
          .eq("id", (rLicense as { holder_id: string }).holder_id)
          .maybeSingle();
        rLicensee = byHolder.data;
      }
      if (!rLicensee) return errorResponse(req, 409, "Licensee not found for renewed license", "NO_LICENSEE");

      // Regenerate certificate with updated expiry. Best-effort.
      try {
        const g = await admin.functions.invoke("generate-license-certificate", {
          body: { mode: "generate", license_id: rLicense.id },
          headers: internalInvokeHeaders(),
        });
        if (g.error || (g.data as any)?.error) throw new Error(g.error?.message || (g.data as any)?.error);
      } catch (e) {
        console.error("generate-license-certificate (renewal) failed:", e);
      }

      const renewedValidUntil = (appData.renewed_valid_until as string | undefined) ?? null;
      const previousValidUntil = (appData.previous_valid_until as string | undefined) ?? null;
      const newValidUntil = renewedValidUntil ?? rLicense.valid_until ?? null;

      return jsonResponse(req, 200, {
        success: true,
        renewal: true,
        message: "License renewed",
        license_number: rLicense.license_number,
        license_id: rLicense.id,
        licensee_id: rLicensee.id,
        valid_from: rLicense.valid_from,
        valid_until: rLicense.valid_until,
        previous_valid_until: previousValidUntil,
        new_valid_until: newValidUntil,
        web_user_created: false,
      });
    }

    // License + licensee must already exist (created atomically by the approval RPC).
    const { data: license } = await admin
      .from("licenses")
      .select("id, license_number, holder_id")
      .eq("application_id", application_id)
      .maybeSingle();
    if (!license) return errorResponse(req, 409, "License not found for approved application", "NO_LICENSE");

    // An institution's record points at its first licence only, so a second or later
    // licence is found through the licence's recorded holder.
    let { data: licensee } = await admin
      .from("licensees")
      .select("id, name")
      .eq("license_id", license.id)
      .maybeSingle();
    if (!licensee && (license as { holder_id?: string | null }).holder_id) {
      const byHolder = await admin
        .from("licensees")
        .select("id, name")
        .eq("id", (license as { holder_id: string }).holder_id)
        .maybeSingle();
      licensee = byHolder.data;
    }
    if (!licensee) return errorResponse(req, 409, "Licensee not found for approved license", "NO_LICENSEE");


    // Licence issue never creates or converts a portal user: the regulator decides who
    // represents the institution, from the admin panel (create-web-user). This step only
    // reports whether a Primary User is still missing and tells staff once per licence.
    const { data: primaryStatus, error: primaryStatusErr } = await admin.rpc(
      "entity_primary_user_status_internal",
      { _entity_id: licensee.id },
    );
    const noticeDecision = primaryUserNoticeDecision(primaryStatus, primaryStatusErr);
    // A failed read is never treated as "no Primary User". The certificate and supervisory
    // steps below still run; the answer is then an error so the provisioning queue retries.
    const primaryStatusUnknown = noticeDecision.kind === "status_unknown";
    if (primaryStatusUnknown) console.error("entity_primary_user_status_internal failed:", primaryStatusErr);
    const primaryUserRequired = noticeDecision.kind === "required";

    if (primaryUserRequired) {
      // One queue row per licence: the idempotency suffix is the licence id, so the first
      // approval, the worker retry and "generate licence" cannot raise it twice.
      try {
        const { data: portal } = await admin
          .from("site_settings").select("value").eq("key", "portal").maybeSingle();
        const { error: noticeErr } = await admin.rpc("notification_enqueue_event", {
          _event_key: PRIMARY_USER_REQUIRED_EVENT,
          _entity_type: PRIMARY_USER_REQUIRED_ENTITY_TYPE,
          _entity_id: licensee.id,
          _payload: primaryUserNoticePayload({
            licenseeId: licensee.id,
            licenseeName: licensee.name,
            licenseId: license.id,
            licenseNumber: license.license_number,
            baseUrl: (portal?.value as Record<string, unknown> | null)?.base_url,
          }),
          _idempotency_suffix: license.id,
        });
        if (noticeErr) console.error("license.primary_user_required enqueue failed:", noticeErr);
      } catch (noticeErr) {
        console.error("license.primary_user_required enqueue failed:", noticeErr);
      }
    }

    // Fire-and-forget: bootstrap supervisory profile (risk rating + plan + actions)
    try {
      await admin.rpc("bootstrap_supervisory_profile", { _license_id: license.id });
    } catch (e) { console.error("bootstrap_supervisory_profile failed:", e); }

    // Fire-and-forget: generate signed license certificate
    // On failure the retry worker picks it up from the provisioning queue.
    try {
      const g = await admin.functions.invoke("generate-license-certificate", {
        body: { mode: "generate", license_id: license.id },
        headers: internalInvokeHeaders(),
      });
      if (g.error || (g.data as any)?.error) throw new Error(g.error?.message || (g.data as any)?.error);
    } catch (e) {
      console.error("generate-license-certificate failed:", e);
      try { await admin.rpc("licensing_provisioning_enqueue", { _application_id: application_id }); }
      catch (qe) { console.error("certificate retry enqueue failed:", qe); }
    }

    if (primaryStatusUnknown) {
      return errorResponse(req, 503, PRIMARY_STATUS_UNAVAILABLE, "PRIMARY_STATUS_UNAVAILABLE");
    }

    return jsonResponse(req, 200, {
      success: true,
      message: "Licensee provisioned",
      license_number: license.license_number,
      license_id: license.id,
      licensee_id: licensee.id,
      web_user_created: false,
      primary_user_required: primaryUserRequired,
    });
  } catch (err) {
    console.error("approve-pre-licensee error:", err);
    return errorResponse(req, 500, err instanceof Error ? err.message : "Internal error", "INTERNAL");
  }
}

Deno.serve(withSecondFactor(handler));
