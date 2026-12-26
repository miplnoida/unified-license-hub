import { describe, expect, it } from 'vitest';
import {
  institutionIds,
  staffRegulatorIds,
  visibleProfiles,
} from '../../../supabase/functions/list-web-users/coverage';

// Owner rule: an institution's portal users are visible only to an officer assigned to every
// regulator of that institution; otherwise Super Administrator only. Internal staff accounts
// are visible only to an officer who covers the regulator that account names.
const rows = [
  { id: 'a', licensee_id: 'inst-1', regulator_id: null },
  { id: 'b', licensee_id: 'inst-2', regulator_id: null },
  { id: 'c', licensee_id: 'inst-1', regulator_id: null },
  { id: 'd', licensee_id: null, regulator_id: null },
  { id: 'e', licensee_id: null, regulator_id: 'reg-1' },
  { id: 'f', licensee_id: null, regulator_id: 'reg-2' },
];

describe('Web Users listing follows the all-regulators rule', () => {
  it('asks about each institution once', () => {
    expect(institutionIds(rows).sort()).toEqual(['inst-1', 'inst-2']);
  });

  it('asks about each staff regulator once', () => {
    expect(staffRegulatorIds(rows).sort()).toEqual(['reg-1', 'reg-2']);
  });

  it('an officer sees only institutions they fully cover', () => {
    expect(
      visibleProfiles(rows, new Set(['inst-1']), new Set(['reg-1']), false).map((r) => r.id),
    ).toEqual(['a', 'c', 'e']);
  });

  it('an officer covering no institution sees no institution account', () => {
    expect(visibleProfiles(rows, new Set(), new Set(), false).map((r) => r.id)).toEqual([]);
  });

  it('an officer who covers one regulator sees only the staff account naming it', () => {
    expect(
      visibleProfiles(rows, new Set(['inst-1']), new Set(['reg-2']), false).map((r) => r.id),
    ).toEqual(['a', 'c', 'f']);
  });

  it('a Super Administrator sees every account', () => {
    expect(visibleProfiles(rows, new Set(), new Set(), true)).toHaveLength(6);
  });
  it('preserves approved current responsibility access without assigning a home regulator', () => {
    const scope = new Map([['d', ['reg-1', 'reg-2']]]);
    expect(visibleProfiles(rows, new Set(), new Set(['reg-1', 'reg-2']), false, scope).map(r => r.id)).toEqual(['d', 'e', 'f']);
    expect(visibleProfiles(rows, new Set(), new Set(['reg-1']), false, scope).map(r => r.id)).toEqual(['e']);
    expect(staffRegulatorIds([rows[3]], scope).sort()).toEqual(['reg-1', 'reg-2']);
  });
});
