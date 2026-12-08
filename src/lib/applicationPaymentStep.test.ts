import { describe, it, expect } from 'vitest';
import { resolvePaymentStep, type PaymentStateSummary } from './applicationPaymentStep';

const base: PaymentStateSummary = {
  ok: true,
  outstanding: 50,
  online: { available: false, reason: 'NO_ACTIVE_GATEWAY' },
  new_attempt_blocked: null,
  submission_eligible: false,
  attempt: null,
};

describe('applicant payment step', () => {
  it('offers Offline, and not Online, while no online gateway is available', () => {
    const d = resolvePaymentStep({ feeAmount: 50, state: base, onlineCheckoutConnected: true });
    expect(d).toEqual({ view: 'choose', canSubmit: false, onlineOffered: false, offlineOffered: true });
  });

  it('offers Online only when the server says it is available and a checkout is connected', () => {
    const available = { ...base, online: { available: true } };
    expect(resolvePaymentStep({ feeAmount: 50, state: available, onlineCheckoutConnected: true }).onlineOffered).toBe(true);
    expect(resolvePaymentStep({ feeAmount: 50, state: available }).onlineOffered).toBe(false);
  });

  it('shows the choice again for an unfinished row left by the old Pay Now button', () => {
    const d = resolvePaymentStep({
      feeAmount: 50,
      state: { ...base, attempt: { id: 'p1', mode: 'online', status: 'initiated' } },
    });
    expect(d.view).toBe('choose');
    expect(d.offlineOffered).toBe(true);
    expect(d.canSubmit).toBe(false);
  });

  it('saved offline details without proof do not allow submission', () => {
    const d = resolvePaymentStep({
      feeAmount: 50,
      state: { ...base, new_attempt_blocked: 'PROOF_REQUIRED', attempt: { id: 'p2', mode: 'offline', status: 'awaiting_proof', proof_count: 0 } },
    });
    expect(d).toEqual({ view: 'proof_required', canSubmit: false, onlineOffered: false, offlineOffered: false });
  });

  it('an accepted offline declaration with proof allows submission', () => {
    const d = resolvePaymentStep({
      feeAmount: 50,
      state: { ...base, new_attempt_blocked: 'AWAITING_FINANCE', submission_eligible: true },
    });
    expect(d.view).toBe('awaiting_finance');
    expect(d.canSubmit).toBe(true);
  });

  it('a declaration the server does not accept for submission keeps Submit closed', () => {
    const d = resolvePaymentStep({
      feeAmount: 50,
      state: { ...base, new_attempt_blocked: 'AWAITING_FINANCE', submission_eligible: false },
    });
    expect(d.canSubmit).toBe(false);
  });

  it('a confirmed payment allows submission and offers no further payment', () => {
    const d = resolvePaymentStep({
      feeAmount: 50,
      state: { ...base, new_attempt_blocked: 'ALREADY_PAID', submission_eligible: true },
    });
    expect(d).toEqual({ view: 'paid', canSubmit: true, onlineOffered: false, offlineOffered: false });
  });

  it('never offers a second payment while Finance is reconciling', () => {
    const d = resolvePaymentStep({
      feeAmount: 50,
      state: { ...base, new_attempt_blocked: 'UNDER_RECONCILIATION', online: { available: true } },
      onlineCheckoutConnected: true,
    });
    expect(d.view).toBe('under_reconciliation');
    expect(d.onlineOffered || d.offlineOffered).toBe(false);
  });

  it('a zero fee needs no payment', () => {
    expect(resolvePaymentStep({ feeAmount: 0, state: null })).toEqual({
      view: 'not_required', canSubmit: true, onlineOffered: false, offlineOffered: false,
    });
  });

  it('an unreadable payment status is not treated as paid or as nothing to pay', () => {
    for (const state of [null, undefined, { ok: false }]) {
      const d = resolvePaymentStep({ feeAmount: 50, state });
      expect(d.view).toBe('unavailable');
      expect(d.canSubmit).toBe(false);
    }
  });
});
