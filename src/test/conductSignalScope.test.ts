import { describe, expect, it } from 'vitest';
import { buildSignalScopePayload, hasSignalScope } from '@/lib/conductSignalScope';

const sectors = [{ id: 's1', regulator_id: 'r1' }, { id: 's2', regulator_id: null }];

describe('new signal scope (DEF-E3-67)', () => {
  it('is not raisable without an institution or a sector', () => {
    expect(hasSignalScope({})).toBe(false);
    expect(hasSignalScope({ institutionId: 'none', sectorId: '' })).toBe(false);
  });

  it('is raisable with either an institution or a sector', () => {
    expect(hasSignalScope({ institutionId: 'i1' })).toBe(true);
    expect(hasSignalScope({ sectorId: 's1' })).toBe(true);
  });

  it('sends the institution alone so the server derives its sector', () => {
    expect(buildSignalScopePayload({ institutionId: 'i1', sectorId: 'none', sectors })).toEqual({ licensee_id: 'i1' });
  });

  it('sends the sector with the regulator that owns it', () => {
    expect(buildSignalScopePayload({ sectorId: 's1', sectors })).toEqual({ sector_id: 's1', regulator_id: 'r1' });
  });

  it('omits the regulator when the sector has none recorded', () => {
    expect(buildSignalScopePayload({ sectorId: 's2', sectors })).toEqual({ sector_id: 's2' });
  });

  it('never sends empty scope values', () => {
    expect(buildSignalScopePayload({ institutionId: '', sectorId: null, sectors })).toEqual({});
  });
});
