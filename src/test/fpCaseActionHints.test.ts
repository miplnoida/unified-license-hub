import { describe, expect, it } from 'vitest';
import { caseActionHint } from '@/lib/fp/caseActionHints';

describe('Fit & Proper case action hints', () => {
  it('gives no hint for an action the server enabled', () => {
    expect(caseActionHint({ code: 'awaiting_committee', enabled: true })).toBeNull();
  });
  it('points a disabled committee referral at committee assignment', () => {
    const h = caseActionHint({ code: 'awaiting_committee', enabled: false });
    expect(h?.section).toBe('committee');
    expect(h?.message).toMatch(/committee is assigned/);
  });
  it('points a disabled determination at the determinations screen', () => {
    const h = caseActionHint({ code: 'determined', enabled: false });
    expect(h?.href).toBe('/fpa/determinations');
  });
  it('always explains an unknown disabled action', () => {
    expect(caseActionHint({ code: 'something_new', enabled: false })?.message).toBeTruthy();
  });
});
