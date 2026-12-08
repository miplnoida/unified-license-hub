// "Simulate PayPal payment" - the QA-only test adapter.
// It stands in for PayPal and nothing else: every outcome goes through the same
// save-then-apply-once confirmation, submission and Finance paths as a real
// PayPal payment. The database refuses it for anyone who is not a registered QA
// account on a QA application, and refuses it entirely in production. The
// amounts always come from the attempt; the request only names an outcome.
// deno-lint-ignore-file no-explicit-any
import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { z } from "npm:zod@3";
import { requireUserPermission } from "../_shared/authz.ts";
import { buildCorsHeaders } from "../_shared/cors.ts";
import { applyEvent, recordEvent, STATE_MESSAGES, stateFromApplied, type AttemptState } from "../_shared/paymentGateway.ts";
import type { GatewayEvent } from "../_shared/paypal.ts";

const Body = z.discriminatedUnion("action", [
  z.object({ action: z.literal("start"), application_id: z.string().uuid() }).strict(),
  z.object({
    action: z.literal("pay"),
    payment_id: z.string().uuid(),
    outcome: z.enum(["success", "pending", "failed", "amount_mismatch", "saved_then_processing_failure"]),
  }).strict(),
  z.object({ action: z.literal("redeliver"), payment_id: z.string().uuid() }).strict(),
  z.object({ action: z.literal("settle_pending"), payment_id: z.string().uuid(), outcome: z.enum(["success", "failed"]) }).strict(),
  z.object({ action: z.literal("cancel"), payment_id: z.string().uuid() }).strict(),
  z.object({ action: z.literal("reverse"), payment_id: z.string().uuid(), kind: z.enum(["reversed", "refunded"]) }).strict(),
  z.object({ action: z.literal("late_completion"), payment_id: z.string().uuid() }).strict(),
]);

Deno.serve(async (req) => {
  { const refused = await secondFactorRefusal(req); if (refused) return refused; }
  const cors = buildCorsHeaders(req);
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
  const answer = (state: AttemptState | "saved_not_applied", extra: Record<string, unknown> = {}) =>
    json({
      ok: true,
      simulated: true,
      state,
      paid: state === "confirmed",
      message: state === "saved_not_applied"
        ? "The confirmation was saved but not applied, as after a processing failure. Redeliver it to apply it."
        : STATE_MESSAGES[state],
      ...extra,
    });
  if (req.method === "OPTIONS") { return new Response("ok", { headers: cors }); }
  if (req.method !== "POST") return json({ ok: false, code: "METHOD_NOT_ALLOWED" }, 405);

  const gate = await requireUserPermission(req);
  if (!gate.ok) return gate.response;

  const parsed = Body.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return json({ ok: false, code: "INVALID", errors: parsed.error.flatten().fieldErrors }, 400);
  const input = parsed.data;
  const admin = gate.adminClient;

  if (input.action === "start") {
    const { data, error } = await gate.authClient.rpc("payment_attempt_start_simulated", { _application_id: input.application_id });
    const attempt = (data ?? {}) as any;
    if (error) return json({ ok: false, code: "UNAVAILABLE", message: "The simulated payment could not be started." });
    if (attempt.ok !== true) return json({ ok: false, code: attempt.code ?? "SIMULATION_NOT_ALLOWED", message: attempt.message ?? "Simulated payment is not available." });
    const orderId = attempt.order_id ?? `SIM-ORDER-${attempt.payment_id}`;
    if (!attempt.order_id) {
      await admin.rpc("payment_gateway_attempt_order_internal", { _payment_id: attempt.payment_id, _order_id: orderId });
    }
    return json({
      ok: true, simulated: true, payment_id: attempt.payment_id, order_id: orderId, reference: attempt.reference,
      fee_amount: attempt.fee_amount, fee_currency: attempt.fee_currency,
      charge_amount: attempt.charge_amount, charge_currency: attempt.charge_currency, charge_fx_rate: attempt.charge_fx_rate,
      gateway_status: attempt.gateway_status, simulation_state: attempt.simulation_state ?? "created", resumed: attempt.resumed === true,
    });
  }

  // Every other action works on the caller's own simulated attempt, and only while simulation is still allowed.
  const { data, error } = await gate.authClient.rpc("payment_attempt_binding", { _payment_id: input.payment_id });
  const attempt = (data ?? {}) as any;
  if (error || attempt.ok !== true || attempt.is_simulation !== true) {
    return json({ ok: false, code: "FORBIDDEN", message: "This is not your simulated payment." }, 403);
  }
  const { data: allowed } = await admin.rpc("payment_simulation_allowed", { _uid: gate.userId, _application_id: attempt.application_id });
  if (allowed !== true) {
    return json({ ok: false, code: "SIMULATION_NOT_ALLOWED", message: "Simulated payment is available only to QA accounts on QA applications in the test environment." }, 403);
  }
  const pid: string = attempt.payment_id;
  const orderId: string = attempt.order_id ?? `SIM-ORDER-${pid}`;
  const captureId = `SIM-CAPTURE-${pid}`;
  const charge = Number(attempt.charge_amount);
  const base = { orderId, captureId, currency: attempt.charge_currency as string, feeAmount: null, feeCurrency: null };
  const completed = (amount = charge): GatewayEvent => ({ kind: "capture_completed", amount, ...base });
  const setState = (state: string) => admin.rpc("payment_simulation_state_set_internal", { _payment_id: pid, _state: state });
  const saveAndApply = async (eventId: string, event: GatewayEvent) => {
    const recorded = await recordEvent(admin, attempt.version_id, eventId, "simulation", event, null, false);
    if (!recorded.recorded || !recorded.eventId) return answer("unknown");
    const applied = await applyEvent(admin, recorded.eventId);
    return answer(stateFromApplied(applied, event.kind), {
      duplicate: applied.duplicate, processing_state: applied.processingState, outcome: applied.outcome, first_delivery: recorded.isNew,
    });
  };
  const open = ["initiated", "pending"].includes(attempt.gateway_status);

  switch (input.action) {
    case "pay": {
      if (!open) return json({ ok: false, code: "ATTEMPT_CLOSED", message: "This payment attempt is closed." });
      await admin.rpc("payment_gateway_attempt_mark_pending_internal", { _payment_id: pid, _simulation_state: "capture_requested" });
      if (input.outcome === "success") return await saveAndApply(`sim-capture:${pid}`, completed());
      if (input.outcome === "amount_mismatch") return await saveAndApply(`sim-mismatch:${pid}`, completed(charge + 1));
      if (input.outcome === "pending") {
        await setState("pending_at_gateway");
        return await saveAndApply(`sim-pending:${pid}`, { kind: "capture_pending", amount: charge, ...base });
      }
      if (input.outcome === "failed") {
        await setState("failed_at_gateway");
        return await saveAndApply(`sim-failed:${pid}`, { kind: "capture_failed", amount: charge, ...base });
      }
      // The gateway took the money and the confirmation was saved, then processing stopped.
      await setState("completed_at_gateway");
      const recorded = await recordEvent(admin, attempt.version_id, `sim-capture:${pid}`, "simulation", completed(), null, false);
      return recorded.recorded ? answer("saved_not_applied", { first_delivery: recorded.isNew }) : answer("unknown");
    }
    case "redeliver":
      return await saveAndApply(`sim-capture:${pid}`, completed());
    case "settle_pending": {
      if (attempt.gateway_status !== "pending") return json({ ok: false, code: "NOT_PENDING", message: "This payment is not pending." });
      if (input.outcome === "success") {
        await setState("completed_at_gateway");
        return await saveAndApply(`sim-capture:${pid}`, completed());
      }
      await setState("failed_at_gateway");
      return await saveAndApply(`sim-failed:${pid}`, { kind: "capture_failed", amount: charge, ...base });
    }
    case "cancel": {
      // Same rule as PayPal: closed only when the gateway shows nothing was captured.
      if (attempt.gateway_status === "cancelled") return answer("cancelled");
      if (!open) return json({ ok: false, code: "ATTEMPT_CLOSED", message: "This payment attempt is closed." });
      if ((attempt.simulation_state ?? "created") !== "created") return answer(attempt.simulation_state === "pending_at_gateway" ? "pending" : "unknown");
      const { data: closed, error: closeErr } = await admin.rpc("payment_attempt_cancel_internal", { _payment_id: pid, _provider_state: "SIMULATED_NOT_PAID", _actor: gate.userId });
      return closeErr || (closed as any)?.ok !== true ? answer("unknown") : answer("cancelled");
    }
    case "reverse":
      return await saveAndApply(`sim-${input.kind}:${pid}`, {
        kind: input.kind === "refunded" ? "capture_refunded" : "capture_reversed", amount: charge, ...base,
      });
    case "late_completion":
      // A fresh completion event for the same capture, arriving late.
      return await saveAndApply(`sim-late:${pid}:${crypto.randomUUID()}`, completed());
  }
});
