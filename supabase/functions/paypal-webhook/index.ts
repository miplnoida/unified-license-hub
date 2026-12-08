// PayPal webhook. No OLRAS sign-in: an event is trusted only after PayPal's own
// signature check passes for the Webhook ID of the set-up version concerned.
//
// Response rule (PayPal redelivers anything that is not 2xx):
//   200  the verified event is durably saved and applied, already processed,
//        or of a type OLRAS does not act on
//   400  malformed, or the signature check did not pass
//   503  the signature could not be checked right now
//   500  the event could not be saved, or was saved but could not be applied
//        (it stays saved and is applied exactly once on redelivery)
// deno-lint-ignore-file no-explicit-any
import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { markPublicFunction } from "../_shared/publicFunction.ts";
import { applyEvent, currentVersionId, loadVersion, recordEvent, sha256Hex } from "../_shared/paymentGateway.ts";
import { eventFromWebhook, readWebhookHeaders, verifyWebhookSignature, webhookHttpStatus, type WebhookStep } from "../_shared/paypal.ts";

markPublicFunction("PayPal webhook: authenticated by PayPal's signature check against the stored Webhook ID, not by a user session");

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const reply = (step: WebhookStep) =>
  new Response(JSON.stringify({ received: webhookHttpStatus(step) === 200, stage: step.stage }), {
    status: webhookHttpStatus(step),
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  { const refused = await secondFactorRefusal(req); if (refused) return refused; }
  if (req.method === "OPTIONS") { return new Response(null, { status: 204 }); }
  if (req.method !== "POST") return new Response(null, { status: 405 });

  const configId = new URL(req.url).searchParams.get("g") ?? "";
  const raw = await req.text();
  const headers = readWebhookHeaders(req.headers);
  if (!UUID.test(configId) || !headers || raw.length === 0 || raw.length > 262_144) return reply({ stage: "malformed" });

  let parsed: any;
  try {
    parsed = JSON.parse(raw);
  } catch {
    return reply({ stage: "malformed" });
  }
  const providerEventId = typeof parsed?.id === "string" ? parsed.id : "";
  if (!providerEventId || providerEventId.length > 120) return reply({ stage: "malformed" });

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

  // Nothing below is trusted yet: the unverified event is read only to find
  // which set-up version's Webhook ID must vouch for it.
  const event = eventFromWebhook(parsed);
  let versionId: string | null = null;
  if (event && (event.orderId || event.captureId)) {
    let q = admin.from("payments").select("gateway_config_version_id").eq("gateway_config_id", configId).limit(1);
    q = event.orderId ? q.eq("gateway_order_id", event.orderId) : q.eq("gateway_capture_id", event.captureId as string);
    const { data: match, error: matchErr } = await q.maybeSingle();
    if (matchErr) return reply({ stage: "verification_unavailable" });
    versionId = (match as any)?.gateway_config_version_id ?? null;
  }
  const current = await currentVersionId(admin, configId);
  const candidates = [...new Set([versionId, current].filter((v): v is string => !!v))];
  if (candidates.length === 0) return reply({ stage: "signature_refused" });

  let verified = false;
  let unavailable = false;
  for (const id of candidates) {
    const version = await loadVersion(admin, id);
    if (!version?.credentials || version.configId !== configId || version.provider !== "paypal") continue;
    try {
      if (await verifyWebhookSignature(version.credentials, version.webhookId, headers, raw)) {
        verified = true;
        break;
      }
    } catch {
      unavailable = true;
    }
  }
  if (!verified) {
    console.error(`paypal-webhook: ${unavailable ? "signature check unavailable" : "signature refused"}`);
    return reply({ stage: unavailable ? "verification_unavailable" : "signature_refused" });
  }

  if (!event) return reply({ stage: "not_acted_on" });

  // Step 1: save. Step 2: apply once. A failure after saving answers 5xx so PayPal redelivers.
  const recorded = await recordEvent(admin, versionId ?? (current as string), providerEventId, "webhook", event, await sha256Hex(raw), true);
  if (!recorded.recorded || !recorded.eventId) return reply({ stage: "record_failed" });
  const applied = await applyEvent(admin, recorded.eventId);
  if (!applied.completed) {
    console.error("paypal-webhook: event saved, apply failed; awaiting redelivery");
    return reply({ stage: "apply_failed" });
  }
  return reply({ stage: "processed" });
});
