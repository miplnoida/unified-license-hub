import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { noticeOverrideMap } from "./noticeOverride.ts";

const ID = "11111111-1111-4111-8111-111111111111";

Deno.test("authorised rewording is kept as plain text", () => {
  const m = noticeOverrideMap([{ binding_id: ID, subject: "Decision on {{application_number}}", body: "Dear applicant,\n\nApproved." }]);
  assertEquals(m.get(ID), { subject: "Decision on {{application_number}}", body: "Dear applicant,\n\nApproved." });
});

Deno.test("active content, header breaks and recipient fields are dropped", () => {
  const m = noticeOverrideMap([{
    binding_id: ID, subject: "Hi\r\nBcc: x@example.org", body: 'ok<script>steal()</script><img src=x onerror=1>',
    recipient_type: "custom_email", recipient_config: { emails: ["x@example.org"] }, template_id: ID,
  }]);
  assertEquals(m.get(ID), { subject: "Hi Bcc: x@example.org", body: "ok" });
  assertEquals(Object.keys(m.get(ID)!).sort(), ["body", "subject"]);
});

Deno.test("malformed entries are ignored", () => {
  assertEquals(noticeOverrideMap("x").size, 0);
  assertEquals(noticeOverrideMap([{ binding_id: "not-an-id", body: "a" }, { binding_id: ID, body: 7 }, null]).size, 0);
});
