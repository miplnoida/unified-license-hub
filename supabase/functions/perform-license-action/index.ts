import { withSecondFactor } from "../_shared/secondFactorGate.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { logSecurityEvent } from "../_shared/audit.ts";
import { requireUserPermission } from "../_shared/authz.ts";

/**
 * CLOSED ROUTE. This function used to set a licence's status directly, which let an officer
 * suspend, revoke or reinstate a licence without a notice, representations or a recorded
 * decision. Licence status now changes only through the `license_lifecycle_step` command
 * (Current step on the licence page). Every call is refused, and the attempt is logged.
 */
function jsonResponse(req: Request, status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...buildCorsHeaders(req), "Content-Type": "application/json" },
  });
}

export async function handler(req: Request): Promise<Response> {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  const gate = await requireUserPermission(req, "license_management", "workflow_action");
  if (!gate.ok) return gate.response;

  // deno-lint-ignore no-explicit-any
  let body: any;
  try { body = await req.json(); } catch { body = {}; }

  try {
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    await logSecurityEvent(admin, {
      actorId: gate.userId,
      eventType: "ACCESS_DENIED",
      targetResource: "license_actions",
      userAgent: req.headers.get("user-agent"),
      detail: {
        reason: "due_process_required",
        license_id: String(body?.license_id ?? "").slice(0, 64),
        action_type: String(body?.action_type ?? "").slice(0, 64),
      },
      metadata: { edge_function: "perform-license-action" },
    });
  } catch (e) {
    console.warn("[perform-license-action] refusal could not be logged", (e as Error)?.message);
  }

  return jsonResponse(req, 200, {
    error: "A licence can only be suspended, revoked or reinstated from Current step on the licence page, after the notice and review steps.",
    code: "DUE_PROCESS_REQUIRED",
  });
}

Deno.serve(withSecondFactor(handler));
