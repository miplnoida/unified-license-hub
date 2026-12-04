import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { checkDestination, checkDestinationShape } from "./safeDestination.ts";

Deno.test("refuses non-https, credentials and internal or private destinations", () => {
  for (const u of [
    "http://example.com", "https://user:pw@example.com", "https://localhost/x", "https://127.0.0.1",
    "https://10.1.2.3", "https://169.254.169.254/latest/meta-data", "https://192.168.1.5", "https://[::1]/",
    "https://kubernetes.default.svc", "https://db.internal", "https://intranet", "not a url",
    "https://[::ffff:10.0.0.1]/", "https://172.20.0.1",
  ]) assertEquals(checkDestinationShape(u).ok, false, u);
});

Deno.test("allows a public https destination", () => {
  assertEquals(checkDestinationShape("https://api.example.com/health").ok, true);
  assertEquals(checkDestinationShape("https://8.8.8.8/").ok, true);
});

Deno.test("refuses a public-looking name that resolves to a private address", async () => {
  const d = await checkDestination("https://api.example.com", (_h, t) => Promise.resolve(t === "A" ? ["10.0.0.7"] : []));
  assertEquals(d.ok, false);
  const ok = await checkDestination("https://api.example.com", (_h, t) => Promise.resolve(t === "A" ? ["93.184.216.34"] : []));
  assertEquals(ok.ok, true);
  const none = await checkDestination("https://api.example.com", () => Promise.reject(new Error("nx")));
  assertEquals(none.ok, false);
});
