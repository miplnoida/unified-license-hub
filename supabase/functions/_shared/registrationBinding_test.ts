import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { bindingAccepts, bindingHash, REGISTRATION_BINDING_REQUIRED } from "./registrationBinding.ts";

Deno.test("a code bound to one browser is refused from another", async () => {
  const a = await bindingHash("a".repeat(64));
  const b = await bindingHash("b".repeat(64));
  assertEquals(bindingAccepts(a, a), true);
  assertEquals(bindingAccepts(a, b), false);
  assertEquals(bindingAccepts(a, null), false);
});

Deno.test("malformed values never produce a binding", async () => {
  assertEquals(await bindingHash("short"), null);
  assertEquals(await bindingHash(42), null);
  assertEquals(await bindingHash("x".repeat(40) + " ;drop"), null);
});

Deno.test("records from screens not yet republished follow the transition switch", () => {
  assertEquals(bindingAccepts(null, null), !REGISTRATION_BINDING_REQUIRED);
});
