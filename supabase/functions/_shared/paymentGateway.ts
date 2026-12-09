// Shared server helpers for the payment gateway functions. Secrets are read
// here with the backend client only and never leave this module in a response.
// deno-lint-ignore-file no-explicit-any
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import type { GatewayEvent, PayPalCredentials } from "./paypal.ts";

export interface GatewayVersion {
  id: string;
  configId: string;
  provider: string;
  environment: "sandbox" | "live";
  clientId: string;
  webhookId: string;
  status: string;
  credentials: PayPalCredentials | null;
}

export async function loadVersion(admin: SupabaseClient, versionId: string): Promise<GatewayVersion | null> {
  const { data: v } = await admin
    .from("payment_gateway_config_versions")
    .select("id, config_id, environment, client_id, webhook_id, status, payment_gateway_configs(provider_code)")
    .eq("id", versionId)
    .maybeSingle();
  if (!v) return null;
  const { data: c } = await admin
    .from("payment_gateway_version_credentials")
    .select("secret_values")
    .eq("version_id", versionId)
    .maybeSingle();
  const secret = (c as any)?.secret_values?.client_secret as string | undefined;
  const row = v as any;
  return {
    id: row.id,
    configId: row.config_id,
    provider: row.payment_gateway_configs?.provider_code ?? "",
    environment: row.environment,
    clientId: row.client_id,
    webhookId: row.webhook_id,
    status: row.status,
    credentials: secret ? { clientId: row.client_id, clientSecret: secret, environment: row.environment } : null,
  };
}

export async function currentVersionId(admin: SupabaseClient, configId: string): Promise<string | null> {
  const { data } = await admin
    .from("payment_gateway_config_versions")
    .select("id")
    .eq("config_id", configId)
    .eq("status", "current")
    .maybeSingle();
  return (data as any)?.id ?? null;
}

export interface RecordedEvent {
  recorded: boolean;
  eventId: string | null;
  isNew: boolean;
  processingState: string | null;
}

/** Step 1: save the event durably. Nothing about the payment changes here. */
export async function recordEvent(
  admin: SupabaseClient,
  versionId: string,
  providerEventId: string,
  source: "webhook" | "capture" | "simulation",
  event: GatewayEvent,
  payloadDigest: string | null,
  signatureVerified: boolean,
): Promise<RecordedEvent> {
  const { data, error } = await admin.rpc("payment_gateway_event_record_internal", {
    _version_id: versionId,
    _provider_event_id: providerEventId,
    _kind: event.kind,
    _source: source,
    _order_id: event.orderId,
    _capture_id: event.captureId,
    _amount: event.amount,
    _currency: event.currency,
    _fee_amount: event.feeAmount,
    _fee_currency: event.feeCurrency,
    _payload_digest: payloadDigest,
    _signature_verified: signatureVerified,
  });
  const r = (data ?? {}) as any;
  if (error || r.ok !== true) return { recorded: false, eventId: null, isNew: false, processingState: null };
  return { recorded: true, eventId: r.event_id, isNew: r.new === true, processingState: r.processing_state ?? null };
}

export interface AppliedEvent {
  /** False only when the database call itself failed; the event stays saved and unapplied. */
  completed: boolean;
  duplicate: boolean;
  processingState: string | null;
  outcome: string | null;
  paymentId: string | null;
}

/** Step 2: apply a saved event exactly once. */
export async function applyEvent(admin: SupabaseClient, eventId: string): Promise<AppliedEvent> {
  const { data, error } = await admin.rpc("payment_gateway_event_apply_internal", { _event_id: eventId });
  if (error || !data) return { completed: false, duplicate: false, processingState: null, outcome: null, paymentId: null };
  const r = data as any;
  return {
    completed: true,
    duplicate: r.duplicate === true,
    processingState: r.processing_state ?? null,
    outcome: typeof r.outcome === "string" ? r.outcome : null,
    paymentId: r.payment_id ?? null,
  };
}

export async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

/** What the payer is told. Money is "confirmed" only for an applied completion. */
export type AttemptState =
  | "confirmed"
  | "pending"
  | "failed"
  | "refused"
  | "held_for_finance"
  | "not_paid"
  | "cancelled"
  | "unknown";

export function stateFromApplied(a: AppliedEvent, kind: GatewayEvent["kind"]): AttemptState {
  if (!a.completed) return "unknown";
  if (a.processingState === "held_for_finance") return "held_for_finance";
  if (a.processingState === "refused") return "refused";
  if (kind === "capture_completed") {
    return a.outcome === "confirmed" || a.outcome === "duplicate_confirmation" || a.outcome === "held_duplicate"
      ? (a.outcome === "held_duplicate" ? "held_for_finance" : "confirmed")
      : "unknown";
  }
  if (kind === "capture_reversed" || kind === "capture_refunded") return "held_for_finance";
  if (kind === "capture_pending") return a.outcome === "pending_recorded" ? "pending" : "unknown";
  if (kind === "capture_failed") return a.outcome === "failed_recorded" ? "failed" : "unknown";
  return "unknown";
}

export const STATE_MESSAGES: Record<AttemptState, string> = {
  confirmed: "Payment confirmed.",
  pending: "PayPal has not yet confirmed this payment. The fee stays outstanding until it does.",
  failed: "The payment was not completed. No money was taken.",
  refused: "The payment confirmation did not match this fee and was not accepted. Finance has been given the details.",
  held_for_finance: "This payment is being reconciled by Finance. No further payment can be made until that is resolved.",
  not_paid: "No payment has been made on this attempt.",
  cancelled: "The payment was cancelled. No money was taken.",
  unknown: "The outcome of this payment is not yet known. It must be confirmed before another payment can start.",
};
