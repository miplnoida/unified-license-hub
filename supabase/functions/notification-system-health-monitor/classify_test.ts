import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { partitionFailures } from "./classify.ts";

const SMTP_THRESHOLD = 3;
const row = (id: string, channel = "email") => ({ channel, entity_id: id, error: "smtp" });

Deno.test("three genuine email failures still reach the alert threshold", async () => {
  const p = await partitionFailures([row("b1"), row("b2"), row("b3")], async () => false);
  assertEquals(p.genuine.filter((r) => r.channel === "email").length >= SMTP_THRESHOLD, true);
  assertEquals(p.qa.length, 0);
});

Deno.test("QA failures never count towards the threshold", async () => {
  const p = await partitionFailures([row("qa1"), row("qa2"), row("qa3"), row("qa4"), row("b1"), row("b2")], async (r) => String(r.entity_id).startsWith("qa"));
  assertEquals(p.genuine.length, 2);
  assertEquals(p.genuine.length >= SMTP_THRESHOLD, false);
  assertEquals(p.qa.length, 4);
});

Deno.test("genuine failures mixed with QA failures still alert on their own count", async () => {
  const p = await partitionFailures([row("qa1"), row("b1"), row("b2"), row("b3")], async (r) => String(r.entity_id).startsWith("qa"));
  assertEquals(p.genuine.length, 3);
});

Deno.test("a row whose origin check fails is reported separately, not counted and not dropped", async () => {
  const p = await partitionFailures([row("x"), row("b1")], async (r) => { if (r.entity_id === "x") throw new Error("lookup down"); return false; });
  assertEquals(p.unclassified.length, 1);
  assertEquals(p.genuine.length, 1);
  assertEquals(p.genuine.length + p.qa.length + p.unclassified.length, 2);
});
