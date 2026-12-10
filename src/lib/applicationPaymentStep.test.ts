import { describe, it, expect } from 'vitest';
import {
  resolvePaymentStep, paymentAlreadyMade, isReviewConfirmed, reviewConfirmedPatch, reviewClearedPatch,
  reviewForwardLabel, answersChanged, wizardStepSave, paymentPageHeading, type PaymentStateSummary,
} from './applicationPaymentStep';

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

describe('review declaration is asked once per application', () => {
  it('a fresh draft has not confirmed review', () => {
    expect(isReviewConfirmed({ draft: {}, paymentMade: false })).toBe(false);
    expect(isReviewConfirmed({ draft: null, paymentMade: false })).toBe(false);
    expect(isReviewConfirmed({ draft: { completed_steps: ['selection', 'forms', 'documents', 'payment'] }, paymentMade: false })).toBe(false);
  });

  it('is remembered from the confirmation saved with the application', () => {
    const draft = reviewConfirmedPatch(new Date('2026-12-08T15:00:00Z'));
    expect(draft.review_confirmed_at).toBe('2026-12-08T15:00:00.000Z');
    expect(isReviewConfirmed({ draft, paymentMade: false })).toBe(true);
  });

  it('is remembered from saved step progress that includes review', () => {
    expect(isReviewConfirmed({ draft: { completed_steps: ['selection', 'forms', 'documents', 'review'] }, paymentMade: false })).toBe(true);
  });

  it('a payment already declared or completed proves review was confirmed', () => {
    expect(paymentAlreadyMade({ ...base, new_attempt_blocked: 'AWAITING_FINANCE', submission_eligible: true })).toBe(true);
    expect(paymentAlreadyMade({ ...base, new_attempt_blocked: 'ALREADY_PAID' })).toBe(true);
    expect(isReviewConfirmed({ draft: {}, paymentMade: true })).toBe(true);
  });

  it('details saved without proof, or an unreadable status, are not a payment made', () => {
    expect(paymentAlreadyMade({ ...base, new_attempt_blocked: 'PROOF_REQUIRED' })).toBe(false);
    expect(paymentAlreadyMade(base)).toBe(false);
    expect(paymentAlreadyMade(null)).toBe(false);
    expect(paymentAlreadyMade({ ok: false, new_attempt_blocked: 'ALREADY_PAID' })).toBe(false);
  });

  it('changing an answer after confirming asks for the declaration once more, even after payment', () => {
    const draft = { ...reviewConfirmedPatch(), completed_steps: ['review'], ...reviewClearedPatch() };
    expect(isReviewConfirmed({ draft, paymentMade: true, sessionFlag: true })).toBe(false);
    expect(isReviewConfirmed({ draft: { ...draft, ...reviewConfirmedPatch() }, paymentMade: false })).toBe(true);
  });

  it('only a real change of answers counts as a change', () => {
    expect(answersChanged({ a: '1', b: '' }, { b: null, a: '1' })).toBe(false);
    expect(answersChanged({ rows: [{ y: 1, m: 2 }] }, { rows: [{ m: 2, y: 1 }] })).toBe(false);
    expect(answersChanged({ a: '1' }, { a: '2' })).toBe(true);
    expect(answersChanged({ rows: [{ y: 1 }] }, { rows: [{ y: 1 }, { y: 2 }] })).toBe(true);
    expect(answersChanged({}, { a: 'x' })).toBe(true);
  });

  it('the Review page leads to payment while a fee is outstanding and to submission afterwards', () => {
    expect(reviewForwardLabel(false)).toBe('Continue to Payment');
    expect(reviewForwardLabel(true)).toBe('Continue to Submit');
  });

  it('the payment page becomes the submission page once payment is made or declared', () => {
    const heading = (state: PaymentStateSummary, settled = false) =>
      paymentPageHeading({ decision: resolvePaymentStep({ feeAmount: 50, state }), settled });
    // Nothing paid: an abandoned earlier attempt reports no block, so the page still asks for payment.
    expect(heading(base)).toMatchObject({ title: 'Application Payment', submitReady: false });
    expect(heading({ ...base, new_attempt_blocked: 'PROOF_REQUIRED' })).toMatchObject({ title: 'Application Payment', submitReady: false });
    // Declared with proof for the full amount.
    const declared = heading({ ...base, new_attempt_blocked: 'AWAITING_FINANCE', submission_eligible: true });
    expect(declared.title).toBe('Submit Application');
    expect(declared.description).toContain('awaiting Finance verification');
    expect(declared.description).not.toMatch(/receipt|pending/i);
    // Declared but not covering the amount payable: not a submission page.
    expect(heading({ ...base, new_attempt_blocked: 'AWAITING_FINANCE', submission_eligible: false }).submitReady).toBe(false);
    expect(heading({ ...base, new_attempt_blocked: 'ALREADY_PAID', submission_eligible: true }).title).toBe('Submit Application');
    expect(heading(base, true).title).toBe('Submit Application');
    expect(heading({ ...base, new_attempt_blocked: 'UNDER_RECONCILIATION' }).submitReady).toBe(false);
    expect(heading({ ok: false }).submitReady).toBe(false);
  });
});

describe('a step change never overwrites the declaration', () => {
  const base = { step: 'payment', completedSteps: ['selection', 'forms', 'documents', 'review'], lastActiveFormTemplateId: null };

  it('an automatic step save carries no declaration fields', () => {
    const saved = wizardStepSave(base);
    expect('review_confirmed_at' in saved).toBe(false);
    expect('review_reconfirm_required' in saved).toBe(false);
    expect(saved.wizard_step).toBe('payment');
  });

  it('the accepting step change carries the acceptance', () => {
    const saved = wizardStepSave({ ...base, extra: reviewConfirmedPatch(new Date('2026-12-09T10:00:00Z')) });
    expect(saved.review_confirmed_at).toBe('2026-12-09T10:00:00.000Z');
    expect(saved.review_reconfirm_required).toBe(false);
  });

  it('a recorded payment does not replace a declaration cleared by a changed answer', () => {
    expect(isReviewConfirmed({ draft: { ...reviewClearedPatch(), completed_steps: ['review'] }, paymentMade: true, sessionFlag: true })).toBe(false);
    expect(isReviewConfirmed({ draft: reviewConfirmedPatch(), paymentMade: true })).toBe(true);
  });
});
