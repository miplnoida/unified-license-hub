// Outbound-request guard for functions that fetch an address taken from settings.
// Only public https destinations are allowed: no credentials in the address, no
// loopback, link-local, private or metadata addresses, whether written literally
// or reached through the host name's DNS records.

export type DestinationDecision = { ok: true; url: URL } | { ok: false; reason: string };

function ipv4Private(ip: string): boolean {
  const p = ip.split(".").map((n) => Number(n));
  if (p.length !== 4 || p.some((n) => !Number.isInteger(n) || n < 0 || n > 255)) return true;
  const [a, b] = p;
  return a === 0 || a === 10 || a === 127 || (a === 100 && b >= 64 && b <= 127) ||
    (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168) ||
    (a === 192 && b === 0) || (a === 198 && (b === 18 || b === 19)) || a >= 224;
}

function ipv6Private(ip: string): boolean {
  const v = ip.toLowerCase().replace(/^\[|\]$/g, "");
  if (v === "::" || v === "::1") return true;
  if (v.startsWith("fc") || v.startsWith("fd") || v.startsWith("fe8") || v.startsWith("fe9") ||
      v.startsWith("fea") || v.startsWith("feb") || v.startsWith("ff")) return true;
  const mapped = v.match(/^::ffff:(\d+\.\d+\.\d+\.\d+)$/);
  if (mapped) return ipv4Private(mapped[1]);
  return v.startsWith("::ffff:") || v.startsWith("64:ff9b:");
}

export function isPrivateAddress(ip: string): boolean {
  return ip.includes(":") ? ipv6Private(ip) : ipv4Private(ip);
}

const BLOCKED_HOST = /(^|\.)(localhost|local|internal|intranet|lan|home|corp|svc|cluster\.local)$/i;

/** Literal checks only (no network). */
export function checkDestinationShape(raw: unknown): DestinationDecision {
  let url: URL;
  try { url = new URL(String(raw ?? "")); } catch { return { ok: false, reason: "invalid_address" }; }
  if (url.protocol !== "https:") return { ok: false, reason: "https_required" };
  if (url.username || url.password) return { ok: false, reason: "credentials_in_address" };
  const host = url.hostname.replace(/^\[|\]$/g, "");
  if (!host || BLOCKED_HOST.test(host) || !host.includes(".") && !host.includes(":")) {
    return { ok: false, reason: "internal_host" };
  }
  const literal = /^[\d.]+$/.test(host) || host.includes(":");
  if (literal && isPrivateAddress(host)) return { ok: false, reason: "private_address" };
  return { ok: true, url };
}

/** Literal checks plus DNS: every address the host resolves to must be public. */
export async function checkDestination(
  raw: unknown,
  resolve: (host: string, type: "A" | "AAAA") => Promise<string[]> = (h, t) => Deno.resolveDns(h, t),
): Promise<DestinationDecision> {
  const shape = checkDestinationShape(raw);
  if (!shape.ok) return shape;
  const host = shape.url.hostname.replace(/^\[|\]$/g, "");
  if (/^[\d.]+$/.test(host) || host.includes(":")) return shape;
  const found: string[] = [];
  for (const type of ["A", "AAAA"] as const) {
    try { found.push(...(await resolve(host, type))); } catch { /* no record of this type */ }
  }
  if (found.length === 0) return { ok: false, reason: "host_not_found" };
  if (found.some(isPrivateAddress)) return { ok: false, reason: "private_address" };
  return shape;
}
