// Asks PayPal what actually happened to the caller's payment attempt.
// A browser cancellation alone never closes an attempt: it is closed only when
// PayPal shows that nothing was captured. A pending or unknown outcome keeps
// the attempt in place, so no second payment can start beside it.
// deno-lint-ignore-file no-explicit-any
import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { z } from "npm:zod@3";
import { requireUserPermission } from "../_shared/authz.ts";
import { buildCorsHeaders } from "../_shared/cors.ts";
import { applyEvent, loadVersion, recordEvent, STATE_MESSAGES, stateFromApplied, type AttemptState } from "../_shared/paymentGateway.ts";
import { getOrder, outcomeFromOrder, type GatewayEvent } from "../_shared/paypal.ts";

const Body = z.object({ payment_id: z.string().uuid(), cancel: z.boolean().optional() }).strict();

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
  const { payment_id, cancel } = parsed.data;

  const { data, error } = await gate.authClient.rpc("payment_attempt_binding", { _payment_id: payment_id });
  const attempt = (data ?? {}) as any;
  if (error || attempt.ok !== true) return json({ ok: false, code: "FORBIDDEN", message: "This payment is not available to you." }, 403);
  if (attempt.is_simulation || attempt.provider !== "paypal") {
    return json({ ok: false, code: "NOT_A_PAYPAL_ATTEMPT", message: "This payment attempt does not use PayPal." });
  }
  if (attempt.gateway_status === "confirmed") return answer(attempt.finance_status === "under_reconciliation" ? "held_for_finance" : "confirmed");
  if (attempt.gateway_status === "cancelled") return answer("cancelled");
  if (attempt.gateway_status === "failed") return answer("failed");
  if (!["initiated", "pending"].includes(attempt.gateway_status)) return answer("unknown");

  const closeIfAsked = async (providerState: string) => {
    if (!cancel) return answer("not_paid");
    const { data: closed, error: closeErr } = await gate.adminClient.rpc("payment_attempt_cancel_internal", {
      _payment_id: payment_id,
      _provider_state: providerState,
      _actor: gate.userId,
    });
    return closeErr || (closed as any)?.ok !== true ? answer("unknown") : answer("cancelled");
  };

  // No order was ever created at PayPal for this attempt: nothing can have been paid.
  if (!attempt.order_id) return await closeIfAsked("NO_ORDER");

  const version = await loadVersion(gate.adminClient, attempt.version_id);
  if (!version?.credentials) return answer("unknown");

  let order: Record<string, unknown>;
  try {
    order = await getOrder(version.credentials, attempt.order_id);
  } catch {
    console.error("paypal-reconcile-attempt: PayPal could not be read");
    return answer("unknown");
  }
  const outcome = outcomeFromOrder(order);
  if (outcome.state === "unknown") return answer("unknown");
  if (outcome.state === "not_paid") return await closeIfAsked(outcome.orderStatus ?? "NOT_PAID");

  const kind: GatewayEvent["kind"] =
    outcome.state === "completed" ? "capture_completed" : outcome.state === "pending" ? "capture_pending" : "capture_failed";
  const event: GatewayEvent = {
    kind,
    orderId: attempt.order_id,
    captureId: outcome.captureId,
    amount: outcome.amount,
    currency: outcome.currency,
    feeAmount: outcome.feeAmount,
    feeCurrency: outcome.feeCurrency,
  };
  const eventId = `${kind === "capture_completed" ? "capture" : kind}:${outcome.captureId ?? attempt.order_id}`;
  const recorded = await recordEvent(gate.adminClient, version.id, eventId, "capture", event, null, false);
  if (!recorded.recorded || !recorded.eventId) return answer("unknown");
  const applied = await applyEvent(gate.adminClient, recorded.eventId);
  return answer(stateFromApplied(applied, kind), { duplicate: applied.duplicate });
});
