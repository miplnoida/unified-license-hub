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
