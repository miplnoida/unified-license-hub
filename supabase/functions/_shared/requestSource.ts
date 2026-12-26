// Which connection a request came from, kept only as a keyed hash so stored values cannot be
// turned back into an address.

/** The address added by the network in front of the backend; a value the caller sends itself is never used. */
export function callerAddress(headers: Headers): string | null {
  const direct = headers.get("cf-connecting-ip")?.trim();
  if (direct) return direct;
  const chain = (headers.get("x-forwarded-for") ?? "").split(",").map((s) => s.trim()).filter(Boolean);
  return chain.length ? chain[chain.length - 1] : null;
}

/** One household or office on IPv6 holds a whole /64, so it counts as one connection. */
export function networkOf(ip: string): string {
  if (!ip.includes(":")) return ip;
  const [head, tail = ""] = ip.toLowerCase().split("::");
  const a = head ? head.split(":") : [];
  const b = tail ? tail.split(":") : [];
  const full = ip.includes("::") ? [...a, ...Array(Math.max(0, 8 - a.length - b.length)).fill("0"), ...b] : a;
  return full.slice(0, 4).map((p) => p.replace(/^0+(?=.)/, "")).join(":") + "::/64";
}

// deno-lint-ignore no-explicit-any
const serverSetting = (name: string): string => (globalThis as any).Deno?.env.get(name) ?? "";

export async function sourceKey(ip: string | null, key = serverSetting("SIGN_IN_SOURCE_KEY")): Promise<string> {
  if (!ip || key.length < 32) return "";
  const enc = new TextEncoder();
  const k = await crypto.subtle.importKey("raw", enc.encode(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", k, enc.encode(networkOf(ip))));
  return Array.from(mac.slice(0, 16)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** Hourly ceiling for requests anyone can make signed out. A failed check refuses, except when the source is unknown. */
export async function withinPublicLimit(
  // deno-lint-ignore no-explicit-any
  admin: any, req: Request, bucket: string, max: number,
): Promise<boolean> {
  const source = await sourceKey(callerAddress(req.headers));
  if (!source) return true;
  const { data, error } = await admin.rpc("public_request_allowed", { _bucket: bucket, _source: source, _max: max });
  return !error && data === true;
}
