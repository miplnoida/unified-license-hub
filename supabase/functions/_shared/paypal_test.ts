// Rules that decide when PayPal's answers count as money.
// Run with: deno test --allow-net --allow-env supabase/functions/_shared/paypal_test.ts
import { assertEquals, assertRejects } from "https://deno.land/std@0.224.0/assert/mod.ts";
import {
  buildOrderBody, buildVerifyBody, captureOrder, checkCredentials, createOrder, eventFromWebhook, outcomeFromOrder,
  PayPalError, paypalAmount, paypalBaseUrl, verifyWebhookSignature, webhookHttpStatus, webhookRegistrationProblems,
  type FetchLike, type PayPalCredentials,
} from "./paypal.ts";
import { stateFromApplied } from "./paymentGateway.ts";

const creds: PayPalCredentials = { clientId: "cid", clientSecret: "s3cret-value", environment: "sandbox" };
const capture = (status: string, value = "370.37") => ({
  id: "CAP1", status, amount: { currency_code: "USD", value },
  seller_receivable_breakdown: { paypal_fee: { currency_code: "USD", value: "11.04" } },
});
const order = (status: string, captures?: unknown[]) => ({
  id: "ORD1", status, purchase_units: [captures ? { payments: { captures } } : {}],
});

Deno.test("a completed capture is the only order state that counts as paid", () => {
  const o = outcomeFromOrder(order("COMPLETED", [capture("COMPLETED")]));
  assertEquals(o.state, "completed");
  if (o.state === "completed") {
    assertEquals([o.captureId, o.amount, o.currency, o.feeAmount, o.feeCurrency], ["CAP1", 370.37, "USD", 11.04, "USD"]);
  }
});

Deno.test("an approved order with no capture is not paid", () => {
  assertEquals(outcomeFromOrder(order("APPROVED")).state, "not_paid");
  assertEquals(outcomeFromOrder(order("CREATED")).state, "not_paid");
  assertEquals(outcomeFromOrder(order("PAYER_ACTION_REQUIRED")).state, "not_paid");
});

Deno.test("a pending capture is pending, never paid and never 'not paid'", () => {
  assertEquals(outcomeFromOrder(order("COMPLETED", [capture("PENDING")])).state, "pending");
});

Deno.test("a declined capture is failed", () => {
  assertEquals(outcomeFromOrder(order("COMPLETED", [capture("DECLINED")])).state, "failed");
});

Deno.test("anything unclear is unknown, so a second payment stays blocked", () => {
  assertEquals(outcomeFromOrder(order("COMPLETED")).state, "unknown");
  assertEquals(outcomeFromOrder(order("COMPLETED", [capture("REFUNDED")])).state, "unknown");
  assertEquals(outcomeFromOrder({}).state, "unknown");
  assertEquals(outcomeFromOrder(null).state, "unknown");
});

Deno.test("webhook events map to OLRAS events; an approval is information only", () => {
  const done = eventFromWebhook({
    event_type: "PAYMENT.CAPTURE.COMPLETED",
    resource: { ...capture("COMPLETED"), supplementary_data: { related_ids: { order_id: "ORD1" } } },
  });
  assertEquals(done, { kind: "capture_completed", orderId: "ORD1", captureId: "CAP1", amount: 370.37, currency: "USD", feeAmount: 11.04, feeCurrency: "USD" });
  assertEquals(eventFromWebhook({ event_type: "CHECKOUT.ORDER.APPROVED", resource: { id: "ORD1" } })?.kind, "order_approved");
  assertEquals(eventFromWebhook({ event_type: "PAYMENT.CAPTURE.PENDING", resource: capture("PENDING") })?.kind, "capture_pending");
  assertEquals(eventFromWebhook({ event_type: "PAYMENT.CAPTURE.DENIED", resource: capture("DECLINED") })?.kind, "capture_failed");
  assertEquals(eventFromWebhook({ event_type: "BILLING.SUBSCRIPTION.CREATED", resource: {} }), null);
});

Deno.test("a refund names the capture it refunds through the 'up' link", () => {
  const e = eventFromWebhook({
    event_type: "PAYMENT.CAPTURE.REFUNDED",
    resource: { id: "REFUND9", amount: { currency_code: "USD", value: "370.37" }, links: [{ rel: "up", href: "https://api.paypal.com/v2/payments/captures/CAP1" }] },
  });
  assertEquals([e?.kind, e?.captureId], ["capture_refunded", "CAP1"]);
  const r = eventFromWebhook({ event_type: "PAYMENT.CAPTURE.REVERSED", resource: { id: "CAP1", amount: { currency_code: "USD", value: "370.37" } } });
  assertEquals([r?.kind, r?.captureId], ["capture_reversed", "CAP1"]);
});

Deno.test("webhook answers follow PayPal's redelivery rule", () => {
  assertEquals(webhookHttpStatus({ stage: "processed" }), 200);
  assertEquals(webhookHttpStatus({ stage: "not_acted_on" }), 200);
  assertEquals(webhookHttpStatus({ stage: "malformed" }), 400);
  assertEquals(webhookHttpStatus({ stage: "signature_refused" }), 400);
  assertEquals(webhookHttpStatus({ stage: "verification_unavailable" }), 503);
  assertEquals(webhookHttpStatus({ stage: "record_failed" }), 500);
  // Saved but not applied: PayPal must redeliver so it is applied once.
  assertEquals(webhookHttpStatus({ stage: "apply_failed" }), 500);
});

Deno.test("only an applied completion is reported to the payer as confirmed", () => {
  const applied = (processingState: string, outcome: string) => ({ completed: true, duplicate: false, processingState, outcome, paymentId: "p" });
  assertEquals(stateFromApplied(applied("applied", "confirmed"), "capture_completed"), "confirmed");
  assertEquals(stateFromApplied(applied("applied", "duplicate_confirmation"), "capture_completed"), "confirmed");
  assertEquals(stateFromApplied(applied("held_for_finance", "held_open_reconciliation"), "capture_completed"), "held_for_finance");
  assertEquals(stateFromApplied(applied("refused", "mismatch"), "capture_completed"), "refused");
  assertEquals(stateFromApplied(applied("applied", "pending_recorded"), "capture_pending"), "pending");
  assertEquals(stateFromApplied(applied("applied", "information_only"), "order_approved"), "unknown");
  assertEquals(stateFromApplied(applied("applied", "reversal_recorded"), "capture_reversed"), "held_for_finance");
  assertEquals(stateFromApplied({ completed: false, duplicate: false, processingState: null, outcome: null, paymentId: null }, "capture_completed"), "unknown");
});

Deno.test("the order carries the server's amount, reference and attempt id", () => {
  const body = buildOrderBody({ requestId: "r", paymentId: "pay-1", reference: "PAY-REF", amount: "370.37", currency: "USD", description: "OLRAS fee" }) as any;
  assertEquals(body.intent, "CAPTURE");
  assertEquals(body.purchase_units[0].amount, { currency_code: "USD", value: "370.37" });
  assertEquals([body.purchase_units[0].custom_id, body.purchase_units[0].reference_id], ["pay-1", "PAY-REF"]);
  assertEquals(paypalAmount(370.365), "370.37");
  assertEquals(paypalAmount(10), "10.00");
});

Deno.test("the raw event is embedded unchanged in the signature check", () => {
  const raw = '{"id":"WH-1",  "resource":{"amount":{"value":"10.00"}}}';
  const body = buildVerifyBody({ authAlgo: "a", certUrl: "c", transmissionId: "t", transmissionSig: "s", transmissionTime: "m" }, "WEBHOOK-ID", raw);
  assertEquals(body.endsWith(`,"webhook_event":${raw}}`), true);
  assertEquals(JSON.parse(body).webhook_id, "WEBHOOK-ID");
});

function fakePayPal(handler: (url: string, init?: RequestInit) => { status: number; body: unknown }): { f: FetchLike; calls: Array<{ url: string; init?: RequestInit }> } {
  const calls: Array<{ url: string; init?: RequestInit }> = [];
  const f: FetchLike = (url, init) => {
    calls.push({ url, init });
    if (url.endsWith("/v1/oauth2/token")) return Promise.resolve(new Response(JSON.stringify({ access_token: "tok" }), { status: 200 }));
    const r = handler(url, init);
    return Promise.resolve(new Response(JSON.stringify(r.body), { status: r.status }));
  };
  return { f, calls };
}

Deno.test("create and capture go to the bound environment with a fixed request id", async () => {
  const { f, calls } = fakePayPal(() => ({ status: 201, body: { id: "ORD1", status: "CREATED" } }));
  await createOrder(creds, { requestId: "pay-1:create", paymentId: "pay-1", reference: "PAY-REF", amount: "10.00", currency: "USD", description: "d" }, f);
  await captureOrder(creds, "ORD1", "pay-1:capture", f);
  const orderCalls = calls.filter((c) => !c.url.endsWith("/token"));
  assertEquals(orderCalls[0].url, `${paypalBaseUrl("sandbox")}/v2/checkout/orders`);
  assertEquals((orderCalls[0].init?.headers as Record<string, string>)["PayPal-Request-Id"], "pay-1:create");
  assertEquals(orderCalls[1].url, `${paypalBaseUrl("sandbox")}/v2/checkout/orders/ORD1/capture`);
  assertEquals((orderCalls[1].init?.headers as Record<string, string>)["PayPal-Request-Id"], "pay-1:capture");
  assertEquals(paypalBaseUrl("live"), "https://api-m.paypal.com");
});

Deno.test("only an exact SUCCESS verifies a webhook", async () => {
  const headers = { authAlgo: "a", certUrl: "c", transmissionId: "t", transmissionSig: "s", transmissionTime: "m" };
  const ok = fakePayPal(() => ({ status: 200, body: { verification_status: "SUCCESS" } }));
  assertEquals(await verifyWebhookSignature(creds, "W", headers, "{}", ok.f), true);
  const bad = fakePayPal(() => ({ status: 200, body: { verification_status: "FAILURE" } }));
  assertEquals(await verifyWebhookSignature(creds, "W", headers, "{}", bad.f), false);
  const none = fakePayPal(() => ({ status: 200, body: {} }));
  assertEquals(await verifyWebhookSignature(creds, "W", headers, "{}", none.f), false);
});

Deno.test("failures carry no secret and say whether a retry may help", async () => {
  const down: FetchLike = () => Promise.resolve(new Response("oops", { status: 503 }));
  const e = await assertRejects(() => checkCredentials(creds, down), PayPalError);
  assertEquals([e.transient, e.message.includes("s3cret-value")], [true, false]);
  const refused: FetchLike = () => Promise.resolve(new Response(JSON.stringify({ error: "invalid_client", error_description: "Client Authentication failed" }), { status: 401 }));
  const e2 = await assertRejects(() => checkCredentials(creds, refused), PayPalError);
  assertEquals([e2.status, e2.transient, e2.issue], [401, false, "invalid_client"]);
  const offline: FetchLike = () => Promise.reject(new Error("dns"));
  const e3 = await assertRejects(() => checkCredentials(creds, offline), PayPalError);
  assertEquals(e3.transient, true);
});

Deno.test("webhook registration must point at OLRAS and cover every needed event", () => {
  const url = "https://x.example/functions/v1/paypal-webhook?g=1";
  const all = ["PAYMENT.CAPTURE.COMPLETED", "PAYMENT.CAPTURE.PENDING", "PAYMENT.CAPTURE.DENIED", "PAYMENT.CAPTURE.REVERSED", "PAYMENT.CAPTURE.REFUNDED"].map((name) => ({ name }));
  assertEquals(webhookRegistrationProblems({ url, event_types: all }, url), []);
  assertEquals(webhookRegistrationProblems({ url, event_types: [{ name: "*" }] }, url), []);
  assertEquals(webhookRegistrationProblems({ url: "https://elsewhere.example/hook", event_types: all }, url).length, 1);
  assertEquals(webhookRegistrationProblems({ url, event_types: all.slice(0, 2) }, url)[0].startsWith("Missing events"), true);
});
