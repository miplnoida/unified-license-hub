import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { emailGateDecision, isQaOriginated, retryMustBeWithheld } from "./qa-suppression.ts";

const QA_REG = "7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece";
const QA_LIC = "b69c4767-20c8-4d19-b314-e4e324ab3c81";
const REAL_LIC = "11111111-2222-4333-8444-555555555555";

// Minimal stand-in for the service client: no network, no email.
function fakeAdmin(tables: Record<string, any[]>, failTable?: string) {
  return {
    from(table: string) {
      let rows = tables[table] || [];
      const b: any = {
        select: () => b,
        in: (col: string, vals: string[]) => { rows = rows.filter((r) => vals.includes(String(r[col]))); return b; },
        eq: (col: string, v: string) => { rows = rows.filter((r) => String(r[col]) === v); return b; },
        limit: () => b,
        maybeSingle: () => Promise.resolve(table === failTable ? { data: null, error: { message: "boom" } } : { data: rows[0] ?? null, error: null }),
        then: (res: any, rej: any) => Promise.resolve(table === failTable ? { data: null, error: { message: "boom" } } : { data: rows, error: null }).then(res, rej),
      };
      return b;
    },
  };
}
const tables = { licenses: [{ id: QA_LIC, regulator_id: QA_REG, application_id: null }, { id: REAL_LIC, regulator_id: "99999999-0000-4000-8000-000000000000", application_id: null }] };

Deno.test("QA origin wins over a template failure for email", () => {
  assertEquals(emailGateDecision("email", true, ["license_type", "notes"]), "qa_suppressed");
  assertEquals(emailGateDecision("email", true, []), "qa_suppressed");
});
Deno.test("genuine email keeps the previous behaviour", () => {
  assertEquals(emailGateDecision("email", false, ["notes"]), "template_failure");
  assertEquals(emailGateDecision("email", false, []), "proceed");
});
Deno.test("in-app handling is unchanged for QA events", () => {
  assertEquals(emailGateDecision("in_app", true, ["notes"]), "template_failure");
  assertEquals(emailGateDecision("in_app", true, []), "proceed");
});
Deno.test("a licence owned by the QA regulator is QA-originated; a genuine licence is not", async () => {
  assertEquals(await isQaOriginated(fakeAdmin(tables), "license", QA_LIC, {}), true);
  assertEquals(await isQaOriginated(fakeAdmin(tables), "license", REAL_LIC, { license_number: "LIC-1" }), false);
});
Deno.test("retries: QA email withheld, genuine email retried, in-app untouched, lookup error withholds", async () => {
  assertEquals(await retryMustBeWithheld(fakeAdmin(tables), { channel: "email", entity_type: "license", entity_id: QA_LIC, payload: {} }), true);
  assertEquals(await retryMustBeWithheld(fakeAdmin(tables), { channel: "email", entity_type: "license", entity_id: REAL_LIC, payload: {}, recipient_email: "officer@regulator.example" }), false);
  assertEquals(await retryMustBeWithheld(fakeAdmin(tables), { channel: "email", entity_id: REAL_LIC, recipient_email: "someone@qa.olras.invalid" }), true);
  assertEquals(await retryMustBeWithheld(fakeAdmin(tables), { channel: "in_app", entity_type: "license", entity_id: QA_LIC }), false);
  assertEquals(await retryMustBeWithheld(fakeAdmin(tables, "licenses"), { channel: "email", entity_type: "license", entity_id: REAL_LIC, payload: {} }), true);
});

// ───────────── E4-B1: three-state origin and the provider-boundary gate ─────────────
import { originHoldCode, resolveEmailOrigin } from "./qa-suppression.ts";
import { originBlock, sendEmailWithFallback, sendViaSmtp } from "./email-provider.ts";

const QA_USER = "aaaaaaaa-1111-4111-8111-aaaaaaaaaaaa";
const REAL_USER = "bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb";
const Q_GENUINE = "cccccccc-3333-4333-8333-cccccccccc01";
const Q_QA = "cccccccc-3333-4333-8333-cccccccccc02";
const Q_UNKNOWN = "cccccccc-3333-4333-8333-cccccccccc03";
const LOG_QA = "dddddddd-4444-4444-8444-dddddddddd01";
const originTables = {
  ...tables,
  qa_identity_registry: [{ user_id: QA_USER, matched_email: "qa-e4-maker@qa.olras.invalid" }, { user_id: "eeeeeeee-5555-4555-8555-eeeeeeeeeeee", matched_email: "legacy.tester@regulator.example" }],
  profiles: [{ id: REAL_USER, email: "officer@regulator.example" }],
  notification_event_queue: [
    { id: Q_GENUINE, qa_origin: false, qa_origin_state: "genuine", qa_origin_reason: "classified_no_test_marker" },
    { id: Q_QA, qa_origin: true, qa_origin_state: "qa", qa_origin_reason: "test_marker_found" },
    { id: Q_UNKNOWN, qa_origin: true, qa_origin_state: "unknown", qa_origin_reason: "classification_error: 22P02" },
  ],
  notification_dispatch_log: [{ id: LOG_QA, entity_type: "license", entity_id: QA_LIC, payload: {} }],
};
const REAL_TO = "officer@regulator.example";

// A provider that must never be reached: any network call fails the test.
function withProviderSpy<T>(fn: (calls: string[]) => Promise<T>): Promise<T> {
  const calls: string[] = [];
  const original = globalThis.fetch;
  globalThis.fetch = ((url: any) => { calls.push(String(url)); return Promise.resolve(new Response(JSON.stringify({ id: "mock-message-id" }), { status: 200, headers: { "Content-Type": "application/json" } })); }) as typeof fetch;
  return fn(calls).finally(() => { globalThis.fetch = original; });
}
const cfg: any = {
  general: { enabled: true, fromName: "OLRAS", fromEmail: "noreply@regulator.example", replyTo: "", autoFallback: false },
  resend: { enabled: true, apiKey: "mock-key", status: "configured" },
  smtp: null,
};

Deno.test("origin: genuine sender, recipient and record classify as genuine", async () => {
  const d = await resolveEmailOrigin(fakeAdmin(originTables), { to: REAL_TO, actorUserId: REAL_USER, entityType: "license", entityId: REAL_LIC, payload: {} });
  assertEquals(d.origin, "genuine");
  assertEquals(originHoldCode(d), null);
});
Deno.test("origin: test recipient address, test sender, registered test recipient and test record are all qa", async () => {
  assertEquals((await resolveEmailOrigin(fakeAdmin(originTables), { to: "someone@qa.olras.invalid" })).origin, "qa");
  assertEquals((await resolveEmailOrigin(fakeAdmin(originTables), { to: REAL_TO, actorUserId: QA_USER })).reason, "qa_sender_identity");
  assertEquals((await resolveEmailOrigin(fakeAdmin(originTables), { to: "Legacy.Tester@regulator.example" })).reason, "qa_recipient_identity");
  assertEquals((await resolveEmailOrigin(fakeAdmin(originTables), { to: REAL_TO, entityType: "license", entityId: QA_LIC })).reason, "qa_source_record");
  assertEquals((await resolveEmailOrigin(fakeAdmin(originTables), { to: REAL_TO, dispatchLogId: LOG_QA })).origin, "qa");
});
Deno.test("origin: queue stamp is honoured for all three states", async () => {
  assertEquals((await resolveEmailOrigin(fakeAdmin(originTables), { to: REAL_TO, queueId: Q_GENUINE })).origin, "genuine");
  assertEquals((await resolveEmailOrigin(fakeAdmin(originTables), { to: REAL_TO, payload: { _queue_id: Q_QA } })).origin, "qa");
  const u = await resolveEmailOrigin(fakeAdmin(originTables), { to: REAL_TO, queueId: Q_UNKNOWN });
  assertEquals(u.origin, "unknown");
  assertEquals(u.reason, "classification_error: 22P02");
  assertEquals(originHoldCode(u), "origin_unknown_held");
});
Deno.test("origin: any lookup failure is unknown, never genuine", async () => {
  for (const t of ["qa_identity_registry", "profiles", "licenses", "notification_event_queue", "notification_dispatch_log", "applications"]) {
    const d = await resolveEmailOrigin(fakeAdmin(originTables, t), { to: REAL_TO, actorUserId: REAL_USER, entityType: "license", entityId: REAL_LIC, queueId: Q_GENUINE, dispatchLogId: LOG_QA === t ? null : undefined, payload: {} });
    assertEquals(d.origin === "genuine", false, `lookup failure on ${t} must not be genuine`);
  }
  const d = await resolveEmailOrigin(fakeAdmin(originTables, "profiles"), { to: REAL_TO, actorUserId: REAL_USER });
  assertEquals(d.origin, "unknown");
});
Deno.test("provider boundary: only a confirmed genuine origin reaches the provider", async () => {
  await withProviderSpy(async (calls) => {
    const none = await sendEmailWithFallback(cfg, { to: REAL_TO, subject: "s", text: "t" });
    assertEquals(none.success, false);
    assertEquals(String(none.error).startsWith("origin_unknown_held"), true);
    const unknown = await sendEmailWithFallback(cfg, { to: REAL_TO, subject: "s", text: "t", origin: { origin: "unknown", reason: "origin_lookup_failed: boom" } });
    assertEquals(unknown.error, "origin_unknown_held: origin_lookup_failed: boom");
    const qa = await sendEmailWithFallback(cfg, { to: REAL_TO, subject: "s", text: "t", origin: { origin: "qa", reason: "qa_sender_identity" } });
    assertEquals(qa.error, "qa_suppressed");
    const qaAddr = await sendEmailWithFallback(cfg, { to: "x@qa.olras.invalid", subject: "s", text: "t", origin: { origin: "genuine", reason: "forged" } });
    assertEquals(qaAddr.error, "qa_suppressed");
    assertEquals(calls.length, 0, "no provider call for held or withheld email");
    const ok = await sendEmailWithFallback(cfg, { to: REAL_TO, subject: "s", text: "t", origin: { origin: "genuine", reason: "classified_no_test_marker" } });
    assertEquals(ok.success, true);
    assertEquals(ok.messageId, "mock-message-id");
    assertEquals(calls.length, 1, "genuine email is sent exactly once (mock provider)");
  });
});
Deno.test("provider boundary: the SMTP sender and test-send gate refuse without a genuine origin", async () => {
  let threw = "";
  try { await sendViaSmtp({ host: "h", port: 587, username: "u", password: "p", encryption: "tls", fromName: "n", fromEmail: "f@regulator.example", enabled: true }, { to: REAL_TO, subject: "s" }); } catch (e) { threw = String((e as Error).message); }
  assertEquals(threw.startsWith("origin_unknown_held"), true);
  assertEquals(originBlock({ to: REAL_TO, origin: { origin: "qa", reason: "qa_sender_identity" } }), "qa_suppressed");
  assertEquals(originBlock({ to: REAL_TO, origin: { origin: "genuine", reason: "classified_no_test_marker" } }), null);
});
