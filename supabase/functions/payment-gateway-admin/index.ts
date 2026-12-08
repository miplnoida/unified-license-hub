// Payment gateway set-up for Super Administrators. Secrets are write-only:
// they are stored by the backend and never returned, logged or echoed.
// A change of Client ID, Client Secret or Webhook ID creates a new set-up
// version that must pass its checks again; payments already in progress keep
// the version they started on.
// deno-lint-ignore-file no-explicit-any
import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { z } from "npm:zod@3";
import { requireUserPermission } from "../_shared/authz.ts";
import { buildCorsHeaders } from "../_shared/cors.ts";
import { currentVersionId, loadVersion } from "../_shared/paymentGateway.ts";
import { checkCredentials, getWebhook, PayPalError, webhookRegistrationProblems } from "../_shared/paypal.ts";

const text = (max: number) => z.string().trim().min(1).max(max);
const Body = z.discriminatedUnion("action", [
  z.object({
    action: z.literal("save_credentials"),
    config_id: z.string().uuid(),
    client_id: text(200).optional(),
    client_secret: text(400).optional(),
    webhook_id: text(200).optional(),
  }).strict(),
  z.object({ action: z.literal("check_credentials"), config_id: z.string().uuid() }).strict(),
  z.object({ action: z.literal("check_webhook"), config_id: z.string().uuid() }).strict(),
]);

export const webhookUrlFor = (projectUrl: string, configId: string) =>
  `${projectUrl.replace(/\/+$/, "")}/functions/v1/paypal-webhook?g=${configId}`;

Deno.serve(async (req) => {
  { const refused = await secondFactorRefusal(req); if (refused) return refused; }
  const cors = buildCorsHeaders(req);
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
  if (req.method === "OPTIONS") { return new Response("ok", { headers: cors }); }
  if (req.method !== "POST") return json({ ok: false, code: "METHOD_NOT_ALLOWED" }, 405);

  const gate = await requireUserPermission(req);
  if (!gate.ok) return gate.response;
  const { data: isSuper, error: superErr } = await gate.adminClient.rpc("is_super_admin", { _user_id: gate.userId });
  if (superErr || isSuper !== true) {
    return json({ ok: false, code: "FORBIDDEN", message: "Only a Super Administrator can change payment gateways." }, 403);
  }

  const parsed = Body.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return json({ ok: false, code: "INVALID", errors: parsed.error.flatten().fieldErrors }, 400);
  const input = parsed.data;

  if (input.action === "save_credentials") {
    const { data, error } = await gate.adminClient.rpc("payment_gateway_version_set_internal", {
      _config_id: input.config_id,
      _actor: gate.userId,
      _client_id: input.client_id ?? null,
      _webhook_id: input.webhook_id ?? null,
      _secret_values: input.client_secret ? { client_secret: input.client_secret } : null,
    });
    if (error) {
      console.error("payment-gateway-admin: credentials could not be saved");
      return json({ ok: false, code: "UNAVAILABLE", message: "The credentials could not be saved. Please try again." });
    }
    const r = (data ?? {}) as any;
    // Only non-secret facts go back to the screen.
    return json(r.ok === true
      ? { ok: true, version_no: r.version_no, retest_required: true, switched_off_for_payers: r.switched_off_for_payers === true, in_flight_on_previous_version: r.in_flight_on_previous_version ?? 0 }
      : { ok: false, code: r.code ?? "INVALID", message: r.message ?? "The credentials could not be saved." });
  }

  const versionId = await currentVersionId(gate.adminClient, input.config_id);
  const version = versionId ? await loadVersion(gate.adminClient, versionId) : null;
  if (!version?.credentials || version.provider !== "paypal") {
    return json({ ok: false, code: "GATEWAY_NOT_CONFIGURED", message: "Save the Client ID, Client Secret and Webhook ID first." });
  }
  const kind = input.action === "check_credentials" ? "credentials" : "webhook";

  let passed = false;
  let detail = "";
  try {
    if (kind === "credentials") {
      await checkCredentials(version.credentials);
      passed = true;
    } else {
      const expected = webhookUrlFor(Deno.env.get("SUPABASE_URL")!, input.config_id);
      const problems = webhookRegistrationProblems(await getWebhook(version.credentials, version.webhookId), expected);
      passed = problems.length === 0;
      detail = problems.join(". ");
    }
  } catch (e) {
    detail = e instanceof PayPalError
      ? (e.status === 401 ? "PayPal did not accept the Client ID and Client Secret for this environment"
        : e.status === 404 ? "PayPal has no webhook with this Webhook ID for these credentials"
        : e.transient ? "PayPal could not be reached. Try again shortly"
        : e.message)
      : "The check could not be completed";
  }
  const { error: saveErr } = await gate.adminClient.rpc("payment_gateway_version_check_internal", {
    _version_id: version.id,
    _actor: gate.userId,
    _kind: kind,
    _passed: passed,
    _detail: detail,
  });
  if (saveErr) return json({ ok: false, code: "UNAVAILABLE", message: "The result of the check could not be recorded. Please try again." });
  return json({ ok: true, check: kind, passed, detail: detail || null });
});
