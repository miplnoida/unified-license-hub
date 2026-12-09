import { describe, expect, it } from 'vitest';
import { RESET_LINK_RESEND_WAIT_SECONDS, resetLinkThrottleSeconds, resetLinkWaitMessage } from '@/lib/passwordResetResend';

describe('reset link resend', () => {
  it('reads the remaining wait when the service refuses a second request as too soon', () => {
    expect(resetLinkThrottleSeconds({
      status: 429,
      code: 'over_email_send_rate_limit',
      message: 'For security purposes, you can only request this after 59 seconds.',
    })).toBe(59);
  });

  it('falls back to the full wait when the refusal names no time', () => {
    expect(resetLinkThrottleSeconds({ status: 429, message: 'email rate limit exceeded' })).toBe(RESET_LINK_RESEND_WAIT_SECONDS);
  });

  it('does not treat a sent request or an unrelated failure as a wait', () => {
    expect(resetLinkThrottleSeconds(null)).toBeNull();
    expect(resetLinkThrottleSeconds({ status: 500, message: 'Error sending recovery email' })).toBeNull();
  });

  it('tells the person to wait instead of saying a new link was sent', () => {
    expect(resetLinkWaitMessage(1)).toContain('wait 1 second before');
    expect(resetLinkWaitMessage(42)).toContain('wait 42 seconds before');
    expect(resetLinkWaitMessage(42)).not.toMatch(/has been sent/i);
  });
});
