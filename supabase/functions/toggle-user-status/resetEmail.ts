import { renderBrandedEmail } from '../_shared/email-layout.ts';
import { loadEmailBranding, type EmailBranding } from '../_shared/email-branding.ts';

/** Matches send-notification's trusted-server direct-email contract. */
export function passwordResetEmailRequest(email: string, actorUserId: string, content: { subject: string; text: string; html: string }) {
  return { type: 'email', to: email, actor_user_id: actorUserId, subject: content.subject, body: content.text, html: content.html };
}

export function passwordResetEmailContent(branding: EmailBranding, fullName: string, email: string, link: string) {
  return {
    subject: 'Reset your password',
    text: `Dear ${fullName},\n\nAn administrator has requested a password reset for your account (${email}).\n\nSet your password using this one-time link:\n${link}\n\nUse only the newest reset email. If the link has expired or has already been used, choose "Forgot password" on the sign-in page to request a new one.\n\nAfter saving your password, sign in with your email and new password.\n\nIf you did not expect this request, contact your administrator.`,
    html: renderBrandedEmail({
      appName: branding.appName,
      logoUrl: branding.logoUrl,
      tagline: branding.tagline,
      brandColor: branding.brandColor,
      eyebrow: 'Account security',
      heading: 'Reset your password',
      intro: `Dear ${fullName}, an administrator has requested a password reset for your account.`,
      details: [{ label: 'Sign-in email', value: email }],
      ctaUrl: link,
      ctaLabel: 'Set your password',
      showCtaFallbackUrl: true,
      paragraphs: [
        'Use the button below to set your password. This link works once and expires. Use only the newest reset email.',
        'If the link has expired or has already been used, choose "Forgot password" on the sign-in page to request a new one.',
        'After saving your password, sign in with your email and new password.',
        'If you did not expect this request, contact your administrator.',
      ],
      supportEmail: branding.supportEmail,
      supportPhone: branding.supportPhone,
      footerText: branding.footerText || undefined,
    }),
  };
}

/** An HTTP 200 alone never proves that the provider accepted an email. */
export async function resetEmailAccepted(send: () => PromiseLike<Response>): Promise<boolean> {
  try {
    const response = await send();
    const result = await response.json();
    return response.ok && result?.success === true;
  } catch {
    return false;
  }
}

export async function passwordResetEmail(admin: unknown, fullName: string, email: string, link: string) {
  return passwordResetEmailContent(await loadEmailBranding(admin), fullName, email, link);
}