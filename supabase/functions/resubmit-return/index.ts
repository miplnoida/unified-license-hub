import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { requireUserPermission, refuseUnlessReturnReadable } from "../_shared/authz.ts";

/**
 * Licensee-side: resubmit a return after an edit request.
 * Closes the open return_requests row and reopens the workflow instance.
 */
function jsonResponse(req: Request, status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...buildCorsHeaders(req), "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  const pre = handleCorsPreflight(req);
  if (pre) return pre;

  const __authzGate = await requireUserPermission(req, "returns_management", "edit");
  if (!__authzGate.ok) return __authzGate.response;
  try {
    const authHeader = req.headers.get("authorization");
    if (!authHeader) return jsonResponse(req, 401, { error: "Missing authorization header", code: "UNAUTHORIZED" });

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;

    // Identity comes from the gate's verified token claims. A second
    // auth.getUser() round-trip can fail with "session not found" after a
    // refresh-token rotation and would surface as a bogus 401.
    const caller = { id: __authzGate.userId, email: __authzGate.email };

    let body: any; try { body = await req.json(); } catch { body = {}; }
    const return_id: string | undefined = body.return_id;
    const comments: string = (body.comments || "").toString();
    if (!return_id) return jsonResponse(req, 400, { error: "return_id is required", code: "BAD_REQUEST" });

    // The edit permission is not enough: the named return must be one this
    // caller may read (own institution, or staff scope). Unknown ids are
    // refused the same way, so ids cannot be probed.
    const scopeRefusal = await refuseUnlessReturnReadable(__authzGate, return_id);
    if (scopeRefusal) return jsonResponse(req, 403, { error: "Forbidden", code: "RETURN_OUT_OF_SCOPE" });

    const admin = createClient(supabaseUrl, serviceKey);
    const { data, error } = await admin.rpc("resubmit_return", {
      _return_id: return_id, _actor_id: caller.id, _comments: comments,
    });
    if (error) return jsonResponse(req, 500, { error: error.message, code: "DB_ERROR" });
    const result = (data || {}) as Record<string, unknown>;
    if (result.error) {
      const status = typeof result.http === "number" ? (result.http as number) : 422;
      return jsonResponse(req, status, result);
    }

    // Re-run prudential evaluation so the new submission is scored server-side.
    try {
      await admin.functions.invoke("evaluate-return-prudential", {
        body: { return_id, dispatch_notifications: true, context: "resubmit" },
        headers: { Authorization: authHeader },
      });
    } catch (e) { console.warn("prudential re-eval on resubmit failed:", e); }

    // Best-effort notification dispatch
    try {
      await admin.functions.invoke("dispatch-notification-event", {
        body: {
          event_key: "return.resubmitted",
          entity_type: "return",
          entity_id: return_id,
          payload: {
            return_id,
            actor_id: caller.id,
            comments,
            action_comments: comments,
            previous_status: "TBR",
            new_status: "SUB",
            resubmitted_at: new Date().toISOString(),
            actor_name: caller.email,
            actor_email: caller.email,
          },
        },
      });
      await admin.functions.invoke("dispatch-notification-event", {
        body: {
          event_key: "return.resubmitted.confirmation",
          entity_type: "return",
          entity_id: return_id,
          payload: {
            return_id,
            actor_id: caller.id,
            comments,
            previous_status: "TBR",
            new_status: "SUB",
            resubmitted_at: new Date().toISOString(),
            actor_name: caller.email,
            actor_email: caller.email,
            cta_label: "View Return",
          },
        },
      });
    } catch (e) { console.warn("dispatch failed:", e); }
    return jsonResponse(req, 200, result);
  } catch (e) {
    return jsonResponse(req, 500, { error: e instanceof Error ? e.message : "Internal", code: "INTERNAL" });
  }
});
