import { describe, expect, it } from 'vitest';
import { institutionIds, visibleProfiles } from '../../../supabase/functions/list-web-users/coverage';

// Owner rule: an institution's portal users are visible only to an officer assigned to every
// regulator of that institution; otherwise Super Administrator only.
const rows = [
  { id: 'a', licensee_id: 'inst-1' },
  { id: 'b', licensee_id: 'inst-2' },
  { id: 'c', licensee_id: 'inst-1' },
  { id: 'd', licensee_id: null },
];

describe('Web Users listing follows the all-regulators rule', () => {
  it('asks about each institution once', () => {
    expect(institutionIds(rows).sort()).toEqual(['inst-1', 'inst-2']);
  });
  it('an officer sees only institutions they fully cover', () => {
    expect(visibleProfiles(rows, new Set(['inst-1']), false).map((r) => r.id)).toEqual(['a', 'c', 'd']);
  });
  it('an officer covering no institution sees no institution account', () => {
    expect(visibleProfiles(rows, new Set(), false).map((r) => r.id)).toEqual(['d']);
  });
  it('a Super Administrator sees every account', () => {
    expect(visibleProfiles(rows, new Set(), true)).toHaveLength(4);
  });
});
