import { describe, expect, it } from 'vitest';
import { onBehalfDecision, refusalMessage } from '../../../supabase/functions/bulk-intake/onBehalf';

// Owner rule (DEF-E4-56): bulk intake may name another person only when the staff member's
// regulator scope covers that person's institution; otherwise Super Administrator only.
const caller = 'staff-1';
const covered = new Set(['inst-1']);

describe('Bulk intake files in another name only within regulator scope', () => {
  it('a row with no email is filed under the caller', () => {
    expect(onBehalfDecision('', caller, undefined, new Set(), false)).toEqual({ ok: true, applicantId: caller });
  });
  it('the caller may name their own account', () => {
    expect(onBehalfDecision('me@x.org', caller, { id: caller, licensee_id: null }, new Set(), false)).toEqual({ ok: true, applicantId: caller });
  });
  it('a person in a covered institution is accepted', () => {
    expect(onBehalfDecision('p@x.org', caller, { id: 'p', licensee_id: 'inst-1' }, covered, false)).toEqual({ ok: true, applicantId: 'p' });
  });
  it('a person in an uncovered institution is refused', () => {
    expect(onBehalfDecision('q@x.org', caller, { id: 'q', licensee_id: 'inst-2' }, covered, false).ok).toBe(false);
  });
  it('a person with no institution is refused', () => {
    expect(onBehalfDecision('r@x.org', caller, { id: 'r', licensee_id: null }, covered, false).ok).toBe(false);
  });
  it('an unknown email gets the same answer as an out-of-scope one', () => {
    const unknown = onBehalfDecision('q@x.org', caller, undefined, covered, false);
    const outOfScope = onBehalfDecision('q@x.org', caller, { id: 'q', licensee_id: 'inst-2' }, covered, false);
    expect(unknown).toEqual({ ok: false, error: refusalMessage('q@x.org') });
    expect(outOfScope).toEqual(unknown);
  });
  it('a Super Administrator may name anyone', () => {
    expect(onBehalfDecision('r@x.org', caller, { id: 'r', licensee_id: null }, new Set(), true)).toEqual({ ok: true, applicantId: 'r' });
  });
});
