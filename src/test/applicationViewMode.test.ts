import { describe, expect, it } from 'vitest';
import { applicationCanViewReview, applicationIsReadOnly } from '@/lib/applicationViewMode';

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
    expect(applicationCanViewReview(false, available)).toBe(false);
  });
  it('keeps the available staff review workspace without a Current Step surface', () => {
    expect(applicationCanViewReview(true, true)).toBe(true);
    expect(applicationCanViewReview(true, false)).toBe(false);
  });
});