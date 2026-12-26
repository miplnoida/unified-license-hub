import { describe, it, expect } from 'vitest';
import { responsibilityState, scopeIsCurrent, portfolioExpected } from '../components/admin/operating-structure/responsibilityState';
const now=Date.parse('2026-12-24T12:00:00Z');
describe('responsibility dates and concurrent version checks', () => {
  it('current responsibility is current', () => expect(responsibilityState({status:'active',effective_from:'2026-01-01'},now)).toBe('current'));
  it('future responsibility is not current', () => expect(responsibilityState({status:'active',effective_from:'2027-01-01'},now)).toBe('future'));
  it('expiry is exclusive at its instant', () => expect(responsibilityState({effective_to:'2026-12-24T12:00:00Z'},now)).toBe('ended'));
  it('ending preserves the row but removes current coverage', () => expect(scopeIsCurrent({ended_at:'2026-12-24'}, {status:'active'},now)).toBe(false));
  it('inactive portfolio cannot give coverage', () => expect(scopeIsCurrent({}, {status:'inactive'},now)).toBe(false));
  it('scope inherits the parent end date', () => expect(scopeIsCurrent({}, {effective_to:'2026-12-23'},now)).toBe(false));
  it('one future sector leaves the other current', () => {
    const p={status:'active',effective_from:'2026-01-01'};
    expect(scopeIsCurrent({effective_from:'2027-01-01'},p,now)).toBe(false);
    expect(scopeIsCurrent({effective_from:'2026-01-01'},p,now)).toBe(true);
  });
  it('version check excludes another officer and regulator', () => {
    expect(portfolioExpected([{id:'b',user_id:'a',regulator_id:'r',updated_at:'2'}, {id:'a',user_id:'a',regulator_id:'r',updated_at:'1'}, {id:'x',user_id:'z',regulator_id:'r',updated_at:'3'}],'a','r')).toEqual([{id:'a',updated_at:'1'},{id:'b',updated_at:'2'}]);
  });
});
