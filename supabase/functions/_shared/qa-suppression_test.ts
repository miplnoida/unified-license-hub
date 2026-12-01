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
