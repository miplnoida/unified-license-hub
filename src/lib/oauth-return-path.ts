/** Canonical same-origin path for a post-sign-in return, or the fallback. */
export function oauthReturnPath(value: unknown, fallback = "/"): string {
  // eslint-disable-next-line no-control-regex -- control characters are exactly what is refused
  if (typeof value !== "string" || !value.startsWith("/") || value.startsWith("//") || /[\\\u0000-\u001f\u007f]/.test(value)) return fallback;
  const origin = "https://app.invalid";
  try {
    const target = new URL(value, origin);
    if (target.origin !== origin || target.pathname.startsWith("//")) return fallback;
    return target.pathname + target.search + target.hash;
  } catch {
    return fallback;
  }
}
