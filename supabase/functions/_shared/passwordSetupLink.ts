// One-time password set-up link for an existing account. The link is single use and expires
// (sign-in service recovery link); it replaces sending a temporary password by email.
type LinkIssuer = { auth: { admin: { generateLink(args: { type: "recovery"; email: string; options?: { redirectTo: string } }): PromiseLike<{ data: { properties?: { action_link?: unknown } | null } | null; error: unknown }> } } };
export async function passwordSetupLink(admin: LinkIssuer, email: string): Promise<string | null> {
  try {
    const base = (Deno.env.get("APP_BASE_URL") || "").replace(/\/+$/, "");
    const { data, error } = await admin.auth.admin.generateLink({
      type: "recovery",
      email,
      ...(base ? { options: { redirectTo: `${base}/reset-password` } } : {}),
    });
    if (error) return null;
    const link = data?.properties?.action_link;
    return typeof link === "string" && link.startsWith("https://") ? link : null;
  } catch {
    return null;
  }
}

/** Wording used when a link is sent, and when one could not be created (no credential is ever included). */
export function passwordSetupParagraph(link: string | null): string {
  return link
    ? `Set your password with this link (it works once and expires):\n${link}\n\nIf the link has expired, choose "Forgot password" on the sign-in page to get a new one.`
    : `To set your password, choose "Forgot password" on the sign-in page and enter this email address.`;
}
