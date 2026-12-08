// PayPal Orders v2 client and the pure rules that turn PayPal answers into
// OLRAS payment events. No secret is ever logged or returned from here.
//
// Money rule: an order approval, a browser return or a pending capture is never
// a payment. Only a COMPLETED capture maps to `capture_completed`.

export type PayPalEnvironment = "sandbox" | "live";

export interface PayPalCredentials {
  clientId: string;
  clientSecret: string;
  environment: PayPalEnvironment;
}

export type FetchLike = (input: string, init?: RequestInit) => Promise<Response>;

export const paypalBaseUrl = (environment: PayPalEnvironment): string =>
  environment === "live" ? "https://api-m.paypal.com" : "https://api-m.sandbox.paypal.com";

/** Events the OLRAS webhook must be subscribed to. */
export const REQUIRED_WEBHOOK_EVENTS = [
  "PAYMENT.CAPTURE.COMPLETED",
  "PAYMENT.CAPTURE.PENDING",
  "PAYMENT.CAPTURE.DENIED",
  "PAYMENT.CAPTURE.REVERSED",
  "PAYMENT.CAPTURE.REFUNDED",
] as const;

export class PayPalError extends Error {
  readonly status: number;
  /** True when trying again later may succeed (network, 429, 5xx). */
  readonly transient: boolean;
  /** PayPal's short issue name when it gave one (e.g. ORDER_NOT_APPROVED). */
  readonly issue: string | null;
  constructor(status: number, issue: string | null, message: string) {
    super(message);
    this.status = status;
    this.issue = issue;
    this.transient = status === 0 || status === 429 || status >= 500;
  }
}

function describeFailure(status: number, text: string): { issue: string | null; message: string } {
  let issue: string | null = null;
  let message = `PayPal answered ${status}`;
  try {
    const body = JSON.parse(text) as Record<string, unknown>;
    const details = Array.isArray(body.details) ? (body.details as Array<Record<string, unknown>>) : [];
    issue = (details[0]?.issue as string | undefined) ?? (body.name as string | undefined) ?? (body.error as string | undefined) ?? null;
    const description = (details[0]?.description as string | undefined) ?? (body.message as string | undefined) ??
      (body.error_description as string | undefined);
    if (issue || description) message = [issue, description].filter(Boolean).join(": ").slice(0, 280);
  } catch {
    // Not JSON: keep the status-only message.
  }
  return { issue, message };
}

async function accessToken(c: PayPalCredentials, f: FetchLike): Promise<string> {
  let res: Response;
  try {
    res = await f(`${paypalBaseUrl(c.environment)}/v1/oauth2/token`, {
      method: "POST",
      headers: {
        Authorization: `Basic ${btoa(`${c.clientId}:${c.clientSecret}`)}`,
        "Content-Type": "application/x-www-form-urlencoded",
        Accept: "application/json",
      },
      body: "grant_type=client_credentials",
    });
  } catch {
    throw new PayPalError(0, "NETWORK", "PayPal could not be reached");
  }
  const text = await res.text();
  if (!res.ok) {
    const d = describeFailure(res.status, text);
    throw new PayPalError(res.status, d.issue, d.message);
  }
  const token = (JSON.parse(text) as { access_token?: string }).access_token;
  if (!token) throw new PayPalError(502, "NO_TOKEN", "PayPal returned no access token");
  return token;
}

async function call(
  c: PayPalCredentials,
  f: FetchLike,
  path: string,
  init: { method: string; body?: string; requestId?: string },
): Promise<Record<string, unknown>> {
  const token = await accessToken(c, f);
  const headers: Record<string, string> = {
    Authorization: `Bearer ${token}`,
    "Content-Type": "application/json",
    Accept: "application/json",
    Prefer: "return=representation",
  };
  if (init.requestId) headers["PayPal-Request-Id"] = init.requestId;
  let res: Response;
  try {
    res = await f(`${paypalBaseUrl(c.environment)}${path}`, { method: init.method, headers, body: init.body });
  } catch {
    throw new PayPalError(0, "NETWORK", "PayPal could not be reached");
  }
  const text = await res.text();
  if (!res.ok) {
    const d = describeFailure(res.status, text);
    throw new PayPalError(res.status, d.issue, d.message);
  }
  return text ? (JSON.parse(text) as Record<string, unknown>) : {};
}

/** Proves the Client ID and Secret work for the chosen environment. */
export async function checkCredentials(c: PayPalCredentials, f: FetchLike = fetch): Promise<void> {
  await accessToken(c, f);
}

export interface CreateOrderInput {
  requestId: string;
  paymentId: string;
  reference: string;
  amount: string;
  currency: string;
  description: string;
}

export function buildOrderBody(input: CreateOrderInput): Record<string, unknown> {
  return {
    intent: "CAPTURE",
    purchase_units: [{
      reference_id: input.reference,
      custom_id: input.paymentId,
      invoice_id: input.reference,
      description: input.description.slice(0, 127),
      amount: { currency_code: input.currency, value: input.amount },
    }],
  };
}

export function createOrder(c: PayPalCredentials, input: CreateOrderInput, f: FetchLike = fetch) {
  return call(c, f, "/v2/checkout/orders", {
    method: "POST",
    requestId: input.requestId,
    body: JSON.stringify(buildOrderBody(input)),
  });
}

export function captureOrder(c: PayPalCredentials, orderId: string, requestId: string, f: FetchLike = fetch) {
  return call(c, f, `/v2/checkout/orders/${encodeURIComponent(orderId)}/capture`, { method: "POST", requestId });
}

export function getOrder(c: PayPalCredentials, orderId: string, f: FetchLike = fetch) {
  return call(c, f, `/v2/checkout/orders/${encodeURIComponent(orderId)}`, { method: "GET" });
}

export function getWebhook(c: PayPalCredentials, webhookId: string, f: FetchLike = fetch) {
  return call(c, f, `/v1/notifications/webhooks/${encodeURIComponent(webhookId)}`, { method: "GET" });
}

export interface WebhookHeaders {
  authAlgo: string;
  certUrl: string;
  transmissionId: string;
  transmissionSig: string;
  transmissionTime: string;
}

export function readWebhookHeaders(h: Headers): WebhookHeaders | null {
  const v = {
    authAlgo: h.get("paypal-auth-algo") ?? "",
    certUrl: h.get("paypal-cert-url") ?? "",
    transmissionId: h.get("paypal-transmission-id") ?? "",
    transmissionSig: h.get("paypal-transmission-sig") ?? "",
    transmissionTime: h.get("paypal-transmission-time") ?? "",
  };
  return Object.values(v).every((x) => x.length > 0) ? v : null;
}

/**
 * The raw event text is embedded unchanged: re-serialising the event can alter
 * it and make PayPal's own check fail. Only an exact "SUCCESS" counts.
 */
export function buildVerifyBody(headers: WebhookHeaders, webhookId: string, rawEvent: string): string {
  const head = JSON.stringify({
    auth_algo: headers.authAlgo,
    cert_url: headers.certUrl,
    transmission_id: headers.transmissionId,
    transmission_sig: headers.transmissionSig,
    transmission_time: headers.transmissionTime,
    webhook_id: webhookId,
  });
  return `${head.slice(0, -1)},"webhook_event":${rawEvent}}`;
}

export async function verifyWebhookSignature(
  c: PayPalCredentials,
  webhookId: string,
  headers: WebhookHeaders,
  rawEvent: string,
  f: FetchLike = fetch,
): Promise<boolean> {
  const answer = await call(c, f, "/v1/notifications/verify-webhook-signature", {
    method: "POST",
    body: buildVerifyBody(headers, webhookId, rawEvent),
  });
  return answer.verification_status === "SUCCESS";
}

// ---------------------------------------------------------------------------
// Pure mapping rules
// ---------------------------------------------------------------------------

export type GatewayEventKind =
  | "capture_completed"
  | "capture_pending"
  | "capture_failed"
  | "capture_reversed"
  | "capture_refunded"
  | "order_approved";

export interface GatewayEvent {
  kind: GatewayEventKind;
  orderId: string | null;
  captureId: string | null;
  amount: number | null;
  currency: string | null;
  feeAmount: number | null;
  feeCurrency: string | null;
}

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === "object" ? (v as Obj) : {});
const str = (v: unknown): string | null => (typeof v === "string" && v.length > 0 ? v : null);
const money = (v: unknown): number | null => {
  const n = typeof v === "string" || typeof v === "number" ? Number(v) : NaN;
  return Number.isFinite(n) ? n : null;
};

function captureFacts(capture: Obj): Pick<GatewayEvent, "captureId" | "amount" | "currency" | "feeAmount" | "feeCurrency"> {
  const amount = obj(capture.amount);
  const fee = obj(obj(capture.seller_receivable_breakdown).paypal_fee);
  return {
    captureId: str(capture.id),
    amount: money(amount.value),
    currency: str(amount.currency_code),
    feeAmount: money(fee.value),
    feeCurrency: str(fee.currency_code),
  };
}

export type OrderOutcome =
  | ({ state: "completed" | "pending" | "failed" } & ReturnType<typeof captureFacts> & { orderStatus: string | null })
  | { state: "not_paid"; orderStatus: string | null }
  | { state: "unknown"; orderStatus: string | null };

/**
 * What an order (from a capture call or a later look-up) says about money.
 * `not_paid` is returned only when PayPal shows no capture at all on an order
 * that was never completed; anything unclear is `unknown` and keeps the
 * attempt closed to a second payment.
 */
export function outcomeFromOrder(order: unknown): OrderOutcome {
  const o = obj(order);
  const orderStatus = str(o.status);
  const units = Array.isArray(o.purchase_units) ? (o.purchase_units as unknown[]) : [];
  const captures: Obj[] = [];
  for (const u of units) {
    const list = obj(obj(u).payments).captures;
    if (Array.isArray(list)) for (const c of list) captures.push(obj(c));
  }
  const withStatus = (s: string) => captures.find((c) => c.status === s);
  const completed = withStatus("COMPLETED");
  if (completed) return { state: "completed", orderStatus, ...captureFacts(completed) };
  const pending = withStatus("PENDING");
  if (pending) return { state: "pending", orderStatus, ...captureFacts(pending) };
  if (captures.length > 0) {
    const allRefused = captures.every((c) => c.status === "DECLINED" || c.status === "FAILED");
    if (allRefused) return { state: "failed", orderStatus, ...captureFacts(captures[captures.length - 1]) };
    return { state: "unknown", orderStatus };
  }
  if (orderStatus && ["CREATED", "SAVED", "APPROVED", "PAYER_ACTION_REQUIRED", "VOIDED"].includes(orderStatus)) {
    return { state: "not_paid", orderStatus };
  }
  return { state: "unknown", orderStatus };
}

function captureIdFromLinks(resource: Obj): string | null {
  const links = Array.isArray(resource.links) ? (resource.links as unknown[]) : [];
  for (const l of links) {
    const link = obj(l);
    const href = str(link.href);
    if (link.rel === "up" && href) {
      const m = /\/captures\/([^/?#]+)/.exec(href);
      if (m) return m[1];
    }
  }
  return null;
}

/** Maps a PayPal webhook event to an OLRAS event, or null for types OLRAS does not act on. */
export function eventFromWebhook(event: unknown): GatewayEvent | null {
  const e = obj(event);
  const type = str(e.event_type);
  const resource = obj(e.resource);
  const relatedOrder = str(obj(obj(resource.supplementary_data).related_ids).order_id);
  switch (type) {
    case "PAYMENT.CAPTURE.COMPLETED":
      return { kind: "capture_completed", orderId: relatedOrder, ...captureFacts(resource) };
    case "PAYMENT.CAPTURE.PENDING":
      return { kind: "capture_pending", orderId: relatedOrder, ...captureFacts(resource) };
    case "PAYMENT.CAPTURE.DENIED":
    case "PAYMENT.CAPTURE.DECLINED":
      return { kind: "capture_failed", orderId: relatedOrder, ...captureFacts(resource) };
    case "PAYMENT.CAPTURE.REVERSED":
      return { kind: "capture_reversed", orderId: relatedOrder, ...captureFacts(resource), captureId: captureIdFromLinks(resource) ?? str(resource.id) };
    case "PAYMENT.CAPTURE.REFUNDED":
      // The resource is the refund; the capture it refunds is named in the "up" link.
      return { kind: "capture_refunded", orderId: relatedOrder, ...captureFacts(resource), captureId: captureIdFromLinks(resource) };
    case "CHECKOUT.ORDER.APPROVED":
      return { kind: "order_approved", orderId: str(resource.id), captureId: null, amount: null, currency: null, feeAmount: null, feeCurrency: null };
    default:
      return null;
  }
}

export type WebhookStep =
  | { stage: "malformed" }
  | { stage: "verification_unavailable" }
  | { stage: "signature_refused" }
  | { stage: "not_acted_on" }
  | { stage: "record_failed" }
  | { stage: "apply_failed" }
  | { stage: "processed" };

/**
 * PayPal's delivery rule: 2xx only once a verified event is durably saved (or
 * already processed); a temporary failure answers 5xx so PayPal redelivers.
 */
export function webhookHttpStatus(step: WebhookStep): number {
  switch (step.stage) {
    case "malformed":
    case "signature_refused":
      return 400;
    case "verification_unavailable":
      return 503;
    case "record_failed":
    case "apply_failed":
      return 500;
    case "not_acted_on":
    case "processed":
      return 200;
  }
}

/** Whether a registered webhook points at OLRAS and listens for every event OLRAS needs. */
export function webhookRegistrationProblems(webhook: unknown, expectedUrl: string): string[] {
  const w = obj(webhook);
  const problems: string[] = [];
  if (str(w.url) !== expectedUrl) problems.push("The webhook address at PayPal is not the OLRAS address shown on this screen");
  const types = Array.isArray(w.event_types) ? (w.event_types as unknown[]).map((t) => str(obj(t).name) ?? "") : [];
  if (!types.includes("*")) {
    const missing = REQUIRED_WEBHOOK_EVENTS.filter((name) => !types.includes(name));
    if (missing.length > 0) problems.push(`Missing events: ${missing.join(", ")}`);
  }
  return problems;
}

/** PayPal amounts are strings with exactly two decimals for the currencies OLRAS charges in. */
export const paypalAmount = (value: number): string => (Math.round(value * 100) / 100).toFixed(2);
