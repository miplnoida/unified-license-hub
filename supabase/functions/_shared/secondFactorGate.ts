// DS-2 stage 4: one shared check in front of every backend function.
// A signed-in session whose account requires the second sign-in check and has
// not passed it is refused before the function body (and any full-rights
// client) runs. The answer always comes from the database for the caller's own
// token; nothing in the request or the browser counts as proof.
//
// Not a user session (signed-out visitor, publishable key, backend credential,
// worker token): the function's own authorization decides, as before.

import { isPasswordLinkToken } from './passwordChangeAuthority.ts';

const GATE_CORS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-supabase-client-platform, x-supabase-client-platform-version, x-supabase-client-runtime, x-supabase-client-runtime-version",
};

export type BearerKind = "none" | "user";

function decodeSegment(segment: string): Record<string, unknown> | null {
  try {
    const b64 = segment.replace(/-/g, "+").replace(/_/g, "/");
    const padded = b64 + "=".repeat((4 - (b64.length % 4)) % 4);
    const parsed = JSON.parse(atob(padded));
    return parsed && typeof parsed === "object" ? (parsed as Record<string, unknown>) : null;
  } catch {
    return null;
  }
}

/**
 * Classifies the Authorization header without trusting it: the token is only
 * read to decide whether the database must be asked. A token that names a user
 * (a subject) and is not a backend or anonymous credential is a user session.
 */
export function classifyBearer(authorization: string | null | undefined): BearerKind {
  if (!authorization) return "none";
  const match = /^Bearer\s+(.+)$/i.exec(authorization.trim());
  if (!match) return "none";
  const parts = match[1].trim().split(".");
  if (parts.length !== 3) return "none";
  const claims = decodeSegment(parts[1]);
  if (!claims) return "none";
  const sub = typeof claims.sub === "string" ? claims.sub : "";
  const role = typeof claims.role === "string" ? claims.role : "";
  if (!sub || role === "service_role" || role === "anon") return "none";
  return "user";
}

export type GateDecision = "allow" | "second_factor_required" | "unauthenticated" | "unavailable" | "recovery_only";

/** Maps the database answer to a decision. Only a literal `true` allows. */
export function decideFromAnswer(status: number, body: unknown): GateDecision {
  if (status === 401) return "unauthenticated";
  if (status >= 200 && status < 300) return body === true ? "allow" : "second_factor_required";
  if (status === 403) return "second_factor_required";
  return "unavailable";
}

function refusal(decision: Exclude<GateDecision, "allow">): Response {
  const status = decision === "second_factor_required" ? 403 : decision === "unauthenticated" ? 401 : 503;
  const code =
    decision === "second_factor_required"
      ? "SECOND_FACTOR_REQUIRED"
      : decision === "unauthenticated"
        ? "UNAUTHENTICATED"
        : decision === "recovery_only" ? "PASSWORD_RECOVERY_ONLY" : "SECOND_FACTOR_CHECK_UNAVAILABLE";
  return new Response(JSON.stringify({ success: false, error: code, code }), {
    status: decision === 'recovery_only' ? 403 : status,
    headers: { ...GATE_CORS, "Content-Type": "application/json" },
  });
}

/**
 * Returns a refusal response, or null when the request may proceed.
 * Anything other than a positive answer for a user session is refused.
 */
export async function secondFactorRefusal(
  req: Request,
  operation: 'protected' | 'password_completion' = 'protected',
): Promise<Response | null> {
  if (req.method === "OPTIONS") return null;
  const authorization = req.headers.get("Authorization") || req.headers.get("authorization");
  if (classifyBearer(authorization) !== "user") return null;
  // Decoding is used only to refuse, never to authorize. Password completion validates the
  // bearer itself and bypasses this generic gate only for its narrow recovery operation.
  const token = /^Bearer\s+(.+)$/i.exec(authorization!.trim())?.[1] ?? '';
  if (isPasswordLinkToken(token)) return refusal('recovery_only');

  // Read through globalThis so the pure decisions above stay importable by the app's tests.
  const env = (globalThis as { Deno?: { env: { get(name: string): string | undefined } } }).Deno?.env;
  const url = env?.get("SUPABASE_URL") || "";
  const key = env?.get("SUPABASE_ANON_KEY") ?? env?.get("SUPABASE_PUBLISHABLE_KEY") ?? "";
  if (!url || !key) return refusal("unavailable");
  try {
    const check = operation === 'password_completion' ? 'password_change_session_allowed' : 'second_factor_satisfied';
    const res = await fetch(`${url}/rest/v1/rpc/${check}`, {
      method: "POST",
      headers: { apikey: key, Authorization: authorization as string, "Content-Type": "application/json" },
      body: "{}",
    });
    let body: unknown = null;
    try {
      body = await res.json();
    } catch {
      body = null;
    }
    const decision = decideFromAnswer(res.status, body);
    return decision === "allow" ? null : refusal(decision);
  } catch {
    return refusal("unavailable");
  }
}

/** Wraps a named handler (`Deno.serve(withSecondFactor(handler))`). */
export function withSecondFactor<T extends unknown[]>(
  handler: (req: Request, ...rest: T) => Response | Promise<Response>,
): (req: Request, ...rest: T) => Promise<Response> {
  return async (req: Request, ...rest: T) => {
    const refused = await secondFactorRefusal(req);
    if (refused) return refused;
    return handler(req, ...rest);
  };
}
