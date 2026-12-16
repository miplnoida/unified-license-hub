import { describe, expect, it } from 'vitest';
import { applicationCanViewCurrentStep, applicationIsReadOnly } from '@/lib/applicationViewMode';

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

describe('Current Step audience', () => {
  it.each([true, false])('never offers Current Step to external pre/post users with workflow available=%s', available => {
    expect(applicationCanViewCurrentStep(false, available)).toBe(false);
  });
  it('keeps the available staff workflow workspace', () => {
    expect(applicationCanViewCurrentStep(true, true)).toBe(true);
    expect(applicationCanViewCurrentStep(true, false)).toBe(false);
  });
});