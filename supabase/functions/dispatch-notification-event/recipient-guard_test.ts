import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { recipientRuleKeys, stripRecipientNamingFields } from "./recipientGuard.ts";

Deno.test("a signed-in caller cannot name another person as recipient", () => {
  const clean = stripRecipientNamingFields(
    { affected_user_id: "victim", submitted_by: "me", member_user_ids: ["me", "other"], custom_target: "victim", note: "kept" },
    "me",
    ["custom_target"],
  );
  assertEquals(clean, { submitted_by: "me", member_user_ids: ["me"], note: "kept" });
});

Deno.test("recipient keys are read from the event's own rules", () => {
  assertEquals(
    recipientRuleKeys([{ type: "payload_user", key: "panel_lead" }, { type: "role", role: "admin" }, { type: "custom_email", key: "contact_email" }]),
    ["panel_lead", "contact_email"],
  );
});
