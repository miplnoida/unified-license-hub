import { describe, it, expect } from "vitest";
import { readFileSync } from "node:fs";

const src = readFileSync("supabase/functions/dispatch-notification-event/index.ts", "utf8");

// Rule: a signed-in caller never chooses who is emailed or what the message says.
describe("dispatch-notification-event caller-controlled fields", () => {
  it("strips recipient, template and wording overrides for non-server callers", () => {
    expect(src).toMatch(/const payload = __workerGate\.ok \? rawPayload : stripCallerControlledNotificationFields\(rawPayload\)/);
    for (const key of ["action_notification_override", "recipient_type", "recipient_config", "template_id", "body_override", "complainant_email"]) {
      const block = src.slice(src.indexOf("CALLER_CONTROLLED_NOTIFICATION_FIELDS = ["), src.indexOf("] as const;"));
      expect(block).toContain(`"${key}"`);
    }
  });
  it("honours a request-named address only for trusted server callers", () => {
    expect(src).toMatch(/trusted_caller === true\s*\n\s*&& typeof rule\.key === "string"/);
    expect(src).toMatch(/trusted_caller: __workerGate\.ok/);
  });
});

// Rule: a signed-in caller can raise an event only about a record their own access lets them read.
describe("dispatch-notification-event record scope", () => {
  it("checks the named record with the caller's own access before any privileged read", () => {
    const scopeAt = src.indexOf("const table = callerScopedTable(entity_type);");
    const firstPrivilegedRead = src.indexOf('.from("notification_event_configs")');
    expect(scopeAt).toBeGreaterThan(0);
    expect(scopeAt).toBeLessThan(firstPrivilegedRead);
    expect(src).toMatch(/if \(!__workerGate\.ok\) \{\s*\n\s*const table = callerScopedTable\(entity_type\);/);
    expect(src).toMatch(/code: "RECORD_OUT_OF_SCOPE"/);
  });
  it("covers applications, complaints, returns, fit-and-proper assessments and licences", () => {
    for (const kind of ["application:", "applications:", "complaint:", "return:", "fp_assessment:", "license:"]) {
      const block = src.slice(src.indexOf("CALLER_SCOPED_ENTITY_TABLES"), src.indexOf("export function callerScopedTable"));
      expect(block).toContain(kind);
    }
  });
  it("rejects a sector or category filter that is not an identifier", () => {
    expect(src).toMatch(/if \(args\.sectorId && !isUuid\(args\.sectorId\)\) return \[\];/);
    expect(src).toMatch(/if \(args\.categoryId && !isUuid\(args\.categoryId\)\) return \[\];/);
  });
});

// Rule: for a signed-in caller the stored record, not the request, says who an event concerns.
describe("dispatch-notification-event record-derived recipients", () => {
  it("prefers the stored applicant, sector and institution for signed-in callers", () => {
    expect(src).toMatch(/const fromRecord = \(stored: unknown, sent: unknown\) => \(__workerGate\.ok \? \(sent \|\| stored\) : \(stored \|\| sent\)\);/);
    for (const line of [
      "vars.applicant_id = fromRecord(app.applicant_id, vars.applicant_id);",
      "vars.licensee_id = fromRecord(app.data?.licensee_id, vars.licensee_id);",
      "vars.applicant_email = fromRecord(registration.email, vars.applicant_email);",
    ]) expect(src).toContain(line);
  });
});
