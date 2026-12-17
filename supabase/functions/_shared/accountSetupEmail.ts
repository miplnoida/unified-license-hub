// Branded "account created" email. It carries a one-time password set-up link as a
// button (with a clickable fallback link) and never a password.
import { renderBrandedEmail } from "./email-layout.ts";
import { defaultEmailBranding, loadEmailBranding, type EmailBranding } from "./email-branding.ts";

export interface AccountSetupEmailArgs {
  fullName: string;
  username: string;
  email: string;
  organisation?: string | null;
  link: string | null;
}

export const ACCOUNT_SETUP_SUBJECT = "Your account is ready: set your password";

export function accountSetupEmailContent(branding: EmailBranding, a: AccountSetupEmailArgs): { text: string; html: string } {
  const where = a.organisation?.trim() || branding.appName || "the platform";
  // Same wording as passwordSetupParagraph; no credential is ever included.
  const setupText = a.link
    ? `Set your password with this link (it works once and expires):\n${a.link}\n\nIf the link has expired, choose "Forgot password" on the sign-in page to get a new one.`
    : `To set your password, choose "Forgot password" on the sign-in page and enter this email address.`;
  const text = `Dear ${a.fullName},\n\nYour account has been created for ${where}.\n\nUsername: ${a.username}\nEmail: ${a.email}\n\n${setupText}\n\nRegards,\nAdministration Team`;
  const html = renderBrandedEmail({
    appName: branding.appName,
    logoUrl: branding.logoUrl,
    tagline: branding.tagline,
    brandColor: branding.brandColor,
    eyebrow: "Account created",
    heading: "Your account is ready",
    intro: `Dear ${a.fullName}, your account has been created for ${where}. Set your password to sign in for the first time.`,
    details: [
      { label: "Username", value: a.username },
      { label: "Email", value: a.email },
    ],
    ...(a.link
      ? { ctaUrl: a.link, ctaLabel: "Set your password", showCtaFallbackUrl: true }
      : {}),
    paragraphs: a.link
      ? [
          "Use the button below to set your password. The link works once and expires.",
          'If the link has expired, choose "Forgot password" on the sign-in page to get a new one.',
        ]
      : ['To set your password, choose "Forgot password" on the sign-in page and enter this email address.'],
    supportEmail: branding.supportEmail,
    supportPhone: branding.supportPhone,
    footerText: branding.footerText || undefined,
  });
  return { text, html };
}

export async function accountSetupEmail(supabase: unknown, a: AccountSetupEmailArgs): Promise<{ text: string; html: string }> {
  let branding: EmailBranding;
  try { branding = await loadEmailBranding(supabase); } catch { branding = defaultEmailBranding(); }
  return accountSetupEmailContent(branding, a);
}
