import { describe, expect, it } from 'vitest';
import {
  EMPTY_PREREQUISITE_DRAFT, prerequisiteDraftProblem, prerequisitePayload, prerequisiteScopeLabel,
  type PrerequisiteRow,
} from '@/lib/licensingPrerequisites';

const REG = 'reg-1';
const row = (over: Partial<PrerequisiteRow>): PrerequisiteRow => ({
  id: 'r1', gate_key: 'fees', applicability: 'REQUIRED', regulator_id: REG, sector_id: null, sub_sector_id: null,
  category_id: null, service_id: null, license_type: null, notes: null, is_active: true, retired_at: null, ...over,
});
const draft = { ...EMPTY_PREREQUISITE_DRAFT, gateKey: 'fees' as const, applicability: 'REQUIRED' as const, reason: 'Fee schedule approved by the Board' };

describe('licence prerequisite settings', () => {
  it('needs a prerequisite, an answer and a reason before saving', () => {
    expect(prerequisiteDraftProblem({ ...draft, gateKey: '' }, [], REG)).toBe('Select the prerequisite.');
    expect(prerequisiteDraftProblem({ ...draft, applicability: '' }, [], REG)).toBe('Select whether the prerequisite applies.');
    expect(prerequisiteDraftProblem({ ...draft, reason: 'ok' }, [], REG)).toContain('reason');
    expect(prerequisiteDraftProblem(draft, [], null)).toBe('Choose the working regulator first.');
    expect(prerequisiteDraftProblem(draft, [], REG)).toBeNull();
  });

  it('keeps the scope hierarchy: a category needs its sub-sector, a sub-sector its sector', () => {
    expect(prerequisiteDraftProblem({ ...draft, categoryId: 'c1' }, [], REG)).toBe('Select the sub-sector of this category.');
    expect(prerequisiteDraftProblem({ ...draft, subSectorId: 'ss1' }, [], REG)).toBe('Select the sector of this sub-sector.');
  });

  it('refuses a second setting for the same prerequisite and scope, but not after retirement or when editing it', () => {
    expect(prerequisiteDraftProblem(draft, [row({})], REG)).toContain('already exists');
    expect(prerequisiteDraftProblem(draft, [row({ retired_at: '2026-12-01T00:00:00Z' })], REG)).toBeNull();
    expect(prerequisiteDraftProblem(draft, [row({})], REG, 'r1')).toBeNull();
    expect(prerequisiteDraftProblem({ ...draft, sectorId: 's1' }, [row({})], REG)).toBeNull();
    expect(prerequisiteDraftProblem(draft, [row({ regulator_id: 'reg-2' })], REG)).toBeNull();
  });

  it('describes the scope in plain words', () => {
    const names = { sectors: { s1: 'Credit Unions' }, subSectors: { ss1: 'Credit Union' }, categories: { c1: 'Community' }, services: {} };
    expect(prerequisiteScopeLabel(row({}), names)).toBe('All licence types of this regulator');
    expect(prerequisiteScopeLabel(row({ sector_id: 's1', sub_sector_id: 'ss1', category_id: 'c1' }), names))
      .toBe('Sector: Credit Unions › Sub-sector: Credit Union › Category: Community');
  });

  it('sends the working regulator and the chosen scope', () => {
    expect(prerequisitePayload({ ...draft, sectorId: 's1', notes: '  ' }, REG)).toEqual({
      gate_key: 'fees', applicability: 'REQUIRED', regulator_id: REG, sector_id: 's1', sub_sector_id: null,
      category_id: null, service_id: null, notes: null, is_active: true,
    });
  });
});
