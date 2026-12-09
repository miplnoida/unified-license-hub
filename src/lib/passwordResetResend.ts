// The account service refuses a second reset email to the same address within this
// window. The Forgot Password screen therefore never claims a new link was sent
// while the window is open: it counts down instead, for every address alike.
export const RESET_LINK_RESEND_WAIT_SECONDS = 60;

type ResetRequestError = { status?: number; code?: string; message?: string } | null | undefined;

/** Seconds the person must still wait when the service refused the request as too soon; null otherwise. */
export function resetLinkThrottleSeconds(error: ResetRequestError): number | null {
  if (!error) return null;
  const tooSoon =
    error.status === 429 ||
    error.code === 'over_email_send_rate_limit' ||
    /only request this after/i.test(error.message ?? '');
  if (!tooSoon) return null;
  const match = /after\s+(\d+)\s+second/i.exec(error.message ?? '');
  const seconds = match ? Number(match[1]) : RESET_LINK_RESEND_WAIT_SECONDS;
  return Math.min(Math.max(seconds, 1), 3600);
}

export function resetLinkWaitMessage(seconds: number): string {
  return `A reset link was requested a moment ago. Please wait ${seconds} second${seconds === 1 ? '' : 's'} before requesting another, and use the link already in your inbox.`;
}

export const RESET_LINK_SINGLE_USE_NOTE =
  'Each reset link works once. If you request another, only the newest link will work.';

export const RESET_LINK_USED_OR_EXPIRED_MESSAGE =
  'This password reset link has already been used or has expired. Each link works once, and only the most recently requested link is valid. Please request a new one.';
