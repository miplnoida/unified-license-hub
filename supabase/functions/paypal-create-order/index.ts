// Creates (or resumes) the PayPal order for the caller's own payment attempt.
// The amount and currency come only from the attempt the database quoted; the
// browser never supplies money values. Creating an order pays nothing.
// deno-lint-ignore-file no-explicit-any
import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { z } from "npm:zod@3";
import { requireUserPermission } from "../_shared/authz.ts";
import { buildCorsHeaders } from "../_shared/cors.ts";
import { loadVersion } from "../_shared/paymentGateway.ts";
import { createOrder, PayPalError, paypalAmount } from "../_shared/paypal.ts";

const Body = z.union([
  z.object({ application_id: z.string().uuid() }).strict(),
  z.object({ payment_id: z.string().uuid() }).strict(),
]);

Deno.serve(async (req) => {
  { const refused = await secondFactorRefusal(req); if (refused) return refused; }
  const cors = buildCorsHeaders(req);
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
  if (req.method === "OPTIONS") { return new Response("ok", { headers: cors }); }
  if (req.method !== "POST") return json({ ok: false, code: "METHOD_NOT_ALLOWED" }, 405);

  const gate = await requireUserPermission(req);
  if (!gate.ok) return gate.response;

  const parsed = Body.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return json({ ok: false, code: "INVALID", errors: parsed.error.flatten().fieldErrors }, 400);

  try {
    // The caller's own token decides what they may pay for; the backend credential is never an identity.
    const { data, error } = "application_id" in parsed.data
      ? await gate.authClient.rpc("payment_attempt_start_online", { _application_id: parsed.data.application_id })
      : await gate.authClient.rpc("payment_attempt_binding", { _payment_id: parsed.data.payment_id });
    if (error) return json({ ok: false, code: "UNAVAILABLE", message: "The payment could not be started. Please try again." });
    const attempt = (data ?? {}) as any;
    if (attempt.ok !== true) return json({ ok: false, code: attempt.code ?? "FORBIDDEN", reason: attempt.reason, message: attempt.message ?? "This payment is not available to you." });
    if (attempt.is_simulation || attempt.provider !== "paypal") {
      return json({ ok: false, code: "NOT_A_PAYPAL_ATTEMPT", message: "This payment attempt does not use PayPal." });
    }
    if (!["initiated", "pending"].includes(attempt.gateway_status)) {
      return json({ ok: false, code: "ATTEMPT_CLOSED", message: "This payment attempt is closed." });
    }

    const publicView = {
      ok: true,
      payment_id: attempt.payment_id,
      reference: attempt.reference,
      client_id: attempt.client_id,
      environment: attempt.environment,
      fee_amount: attempt.fee_amount,
      fee_currency: attempt.fee_currency,
      charge_amount: attempt.charge_amount,
      charge_currency: attempt.charge_currency,
      charge_fx_rate: attempt.charge_fx_rate,
      gateway_status: attempt.gateway_status,
      is_gateway_test: attempt.is_gateway_test === true,
    };
    if (attempt.order_id) return json({ ...publicView, order_id: attempt.order_id, resumed: true });

    const version = await loadVersion(gate.adminClient, attempt.version_id);
    if (!version?.credentials) {
      return json({ ok: false, code: "GATEWAY_NOT_CONFIGURED", message: "Online payment is not available. Please use an offline payment method." });
    }
    const order = await createOrder(version.credentials, {
      requestId: `${attempt.payment_id}:create`,
      paymentId: attempt.payment_id,
      reference: attempt.reference,
      amount: paypalAmount(Number(attempt.charge_amount)),
      currency: attempt.charge_currency,
      description: `OLRAS fee ${attempt.reference}`,
    });
    const orderId = typeof order.id === "string" ? order.id : "";
    if (!orderId) return json({ ok: false, code: "GATEWAY_ERROR", message: "PayPal did not return an order. Please try again." });

    const { data: bound, error: bindErr } = await gate.adminClient.rpc("payment_gateway_attempt_order_internal", {
      _payment_id: attempt.payment_id,
      _order_id: orderId,
    });
    if (bindErr || (bound as any)?.ok !== true) {
      return json({ ok: false, code: "ORDER_NOT_BOUND", message: "The payment could not be prepared. Please try again." });
    }
    return json({ ...publicView, order_id: (bound as any).order_id ?? orderId, resumed: false });
  } catch (e) {
    if (e instanceof PayPalError) {
      console.error(`paypal-create-order: PayPal ${e.status} ${e.issue ?? ""}`);
      return json({ ok: false, code: "GATEWAY_ERROR", gateway_status: e.status, issue: e.issue, message: "PayPal could not start this payment. Please try again or use an offline payment method." });
    }
    console.error("paypal-create-order: unexpected failure");
    return json({ ok: false, code: "UNAVAILABLE", message: "The payment could not be started. Please try again." });
  }
});
