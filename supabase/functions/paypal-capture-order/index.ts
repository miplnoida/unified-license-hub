// Captures the caller's approved PayPal order on the server. The fee is marked
// paid only when PayPal answers with a COMPLETED capture whose amount and
// currency match the attempt; approval, a browser return or a pending capture
// never pays a fee. Repeating this call is safe (fixed PayPal-Request-Id and
// a saved-then-applied-once confirmation).
// deno-lint-ignore-file no-explicit-any
import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { z } from "npm:zod@3";
import { requireUserPermission } from "../_shared/authz.ts";
import { buildCorsHeaders } from "../_shared/cors.ts";
import { applyEvent, loadVersion, recordEvent, STATE_MESSAGES, stateFromApplied, type AttemptState } from "../_shared/paymentGateway.ts";
import { captureOrder, outcomeFromOrder, PayPalError, type GatewayEvent } from "../_shared/paypal.ts";

const Body = z.object({ payment_id: z.string().uuid(), order_id: z.string().min(1).max(64) }).strict();

Deno.serve(async (req) => {
  { const refused = await secondFactorRefusal(req); if (refused) return refused; }
  const cors = buildCorsHeaders(req);
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
  const answer = (state: AttemptState, extra: Record<string, unknown> = {}) =>
    json({ ok: true, state, paid: state === "confirmed", message: STATE_MESSAGES[state], ...extra });
  if (req.method === "OPTIONS") { return new Response("ok", { headers: cors }); }
  if (req.method !== "POST") return json({ ok: false, code: "METHOD_NOT_ALLOWED" }, 405);

  const gate = await requireUserPermission(req);
  if (!gate.ok) return gate.response;

  const parsed = Body.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return json({ ok: false, code: "INVALID", errors: parsed.error.flatten().fieldErrors }, 400);
  const { payment_id, order_id } = parsed.data;

  const { data, error } = await gate.authClient.rpc("payment_attempt_binding", { _payment_id: payment_id });
  const attempt = (data ?? {}) as any;
  if (error || attempt.ok !== true) return json({ ok: false, code: "FORBIDDEN", message: "This payment is not available to you." }, 403);
  if (attempt.is_simulation || attempt.provider !== "paypal" || attempt.order_id !== order_id) {
    return json({ ok: false, code: "ORDER_MISMATCH", message: "This order does not belong to the payment attempt." });
  }
  if (attempt.gateway_status === "confirmed") return answer(attempt.finance_status === "under_reconciliation" ? "held_for_finance" : "confirmed");
  if (!["initiated", "pending"].includes(attempt.gateway_status)) {
    return json({ ok: false, code: "ATTEMPT_CLOSED", message: "This payment attempt is closed." });
  }

  const version = await loadVersion(gate.adminClient, attempt.version_id);
  if (!version?.credentials) return answer("unknown");

  // From here the outcome is unknown until PayPal says otherwise: no second attempt may open.
  await gate.adminClient.rpc("payment_gateway_attempt_mark_pending_internal", { _payment_id: payment_id });

  let order: Record<string, unknown>;
  try {
    order = await captureOrder(version.credentials, order_id, `${payment_id}:capture`);
  } catch (e) {
    const issue = e instanceof PayPalError ? e.issue : null;
    console.error(`paypal-capture-order: PayPal ${e instanceof PayPalError ? e.status : "error"} ${issue ?? ""}`);
    if (issue === "ORDER_NOT_APPROVED" || issue === "PAYER_ACTION_REQUIRED" || issue === "INSTRUMENT_DECLINED") {
      return answer("not_paid", { issue });
    }
    return answer("unknown", { issue });
  }

  const outcome = outcomeFromOrder(order);
  if (outcome.state === "not_paid") return answer("not_paid");
  if (outcome.state === "unknown") return answer("unknown");

  const kind: GatewayEvent["kind"] =
    outcome.state === "completed" ? "capture_completed" : outcome.state === "pending" ? "capture_pending" : "capture_failed";
  const event: GatewayEvent = {
    kind,
    orderId: order_id,
    captureId: outcome.captureId,
    amount: outcome.amount,
    currency: outcome.currency,
    feeAmount: outcome.feeAmount,
    feeCurrency: outcome.feeCurrency,
  };
  // One identity per capture and state, shared with the status check, so a repeat is recognised.
  const eventId = `${kind === "capture_completed" ? "capture" : kind}:${outcome.captureId ?? order_id}`;
  const recorded = await recordEvent(gate.adminClient, version.id, eventId, "capture", event, null, false);
  if (!recorded.recorded || !recorded.eventId) return answer("unknown");
  const applied = await applyEvent(gate.adminClient, recorded.eventId);
  return answer(stateFromApplied(applied, kind), { duplicate: applied.duplicate });
});
