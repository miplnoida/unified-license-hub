import { describe, expect, it } from 'vitest';
import { paymentSubmissionAllowed, zeroFeeNeedsConfirmation } from '@/lib/paymentSubmissionAllowed';

describe('post-licence payment submission authority', () => {
  it('does not unlock for a zero amount with missing fee configuration', () => {
    expect(paymentSubmissionAllowed({ ok: true, outstanding: 0, submission_eligible: false })).toBe(false);
  });
  it('accepts explicit server eligibility, including a configured zero fee', () => {
    expect(paymentSubmissionAllowed({ ok: true, outstanding: 0, submission_eligible: true })).toBe(true);
  });
  it('refuses unavailable or refused financial state', () => {
    expect(paymentSubmissionAllowed(null)).toBe(false);
    expect(paymentSubmissionAllowed({ ok: false, submission_eligible: true })).toBe(false);
  });
  it('offers zero-fee confirmation only for an explicit configured zero fee', () => {
    expect(zeroFeeNeedsConfirmation('WAIVED_OR_ZERO_RATED', [{ amount: 0 }], false)).toBe(true);
    expect(zeroFeeNeedsConfirmation('NO_FEE_RESOLVED', [], false)).toBe(false);
    expect(zeroFeeNeedsConfirmation('WAIVED_OR_ZERO_RATED', [{ amount: 0 }], true)).toBe(false);
  });
});