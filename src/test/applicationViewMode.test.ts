import { describe, expect, it } from 'vitest';
import { applicationCanInitiatePayment, applicationCanViewReview, applicationIsReadOnly, applicationRfiCanRespond } from '@/lib/applicationViewMode';

describe('application View mode', () => {
  it('opens applicant detail links read-only by default', () => {
    expect(applicationIsReadOnly(new URLSearchParams(), false)).toBe(true);
  });
  it.each(['view=readonly', 'view=submitted', 'view=readonly&mode=edit', 'view=submitted&tab=request-edit'])('keeps an explicit View read-only: %s', query => {
    expect(applicationIsReadOnly(new URLSearchParams(query), false)).toBe(true);
  });
  it.each(['mode=edit', 'mode=complete', 'tab=request-edit'])('allows an explicit journey without changing server permissions: %s', query => {
    expect(applicationIsReadOnly(new URLSearchParams(query), false)).toBe(false);
  });
  it('preserves the staff review workspace', () => {
    expect(applicationIsReadOnly(new URLSearchParams(), true)).toBe(false);
    expect(applicationIsReadOnly(new URLSearchParams('view=readonly'), true)).toBe(true);
  });
});

describe('Review audience', () => {
  it.each([true, false])('never offers the review workspace to external pre/post users with workflow available=%s', available => {
    expect(applicationCanViewReview(false)).toBe(false);
  });
  it('keeps Current Step discoverable for internal staff independently of action availability', () => {
    expect(applicationCanViewReview(true)).toBe(true);
  });
});

describe('Payment from application View', () => {
  it.each(['submitted=1', 'view=readonly', 'view=submitted', ''])('keeps answers read-only but allows the owner to pay: %s', query => {
    expect(applicationIsReadOnly(new URLSearchParams(query), false)).toBe(true);
    expect(applicationCanInitiatePayment(true, 'submitted')).toBe(true);
  });
  it.each(['draft', 'in_progress', 'submitted', 'approved'])('does not offer payment to another user: %s', status => {
    expect(applicationCanInitiatePayment(false, status)).toBe(false);
  });
  it.each(['cancelled', 'withdrawn', 'rejected'])('keeps closed application payment unavailable: %s', status => {
    expect(applicationCanInitiatePayment(true, status)).toBe(false);
  });
});
describe('Answering an information request', () => {
  it.each(['tab=rfi', '', 'mode=edit&tab=rfi'])('lets the owner answer from an ordinary link: %s', query => {
    expect(applicationRfiCanRespond(new URLSearchParams(query), true, true)).toBe(true);
  });
  it.each(['view=readonly&tab=rfi', 'view=submitted'])('keeps an explicit View read-only: %s', query => {
    expect(applicationRfiCanRespond(new URLSearchParams(query), true, true)).toBe(false);
  });
  it('never offers the answer box to another user or when the server does not allow changes', () => {
    expect(applicationRfiCanRespond(new URLSearchParams('tab=rfi'), false, true)).toBe(false);
    expect(applicationRfiCanRespond(new URLSearchParams('tab=rfi'), true, false)).toBe(false);
    expect(applicationRfiCanRespond(new URLSearchParams('tab=rfi'), true, undefined)).toBe(false);
  });
});
