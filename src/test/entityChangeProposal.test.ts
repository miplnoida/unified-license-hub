import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { changeValueText, proposeChangeErrors, type ProposeChangeValues } from '@/lib/entityChangeProposal';

const base: ProposeChangeValues = {
  kind: 'REGISTERED_ADDRESS', address: '14 Bridge Street, Castries', ownerName: '', ownerKind: 'PERSON',
  economic: '', voting: '', summary: 'Office relocation', fileCount: 1,
};
const migration = readFileSync(
  resolve(__dirname, '../../drizzle/migrations/0160_institution_change_proposals_with_evidence.sql'), 'utf8');

describe('institution change proposals', () => {
  it('requires a new address, a reason and a supporting document', () => {
    expect(proposeChangeErrors(base)).toEqual({});
    expect(proposeChangeErrors({ ...base, address: '  ' }).address).toBeTruthy();
    expect(proposeChangeErrors({ ...base, summary: '' }).summary).toBeTruthy();
    expect(proposeChangeErrors({ ...base, fileCount: 0 }).evidence).toBeTruthy();
    expect(proposeChangeErrors(base, '14 bridge street, castries').address).toMatch(/same as the current/);
  });

  it('accepts ownership percentages above 0 up to 100 and refuses signs in a person name', () => {
    const own: ProposeChangeValues = { ...base, kind: 'OWNERSHIP', ownerName: 'Marcia St. Rose-Felix', economic: '40', voting: '0' };
    expect(proposeChangeErrors(own)).toEqual({});
    expect(proposeChangeErrors({ ...own, economic: '0' }).economic).toBeTruthy();
    expect(proposeChangeErrors({ ...own, economic: '100.5' }).economic).toBeTruthy();
    expect(proposeChangeErrors({ ...own, economic: '-5' }).economic).toBeTruthy();
    expect(proposeChangeErrors({ ...own, voting: '101' }).voting).toBeTruthy();
    expect(proposeChangeErrors({ ...own, ownerName: 'Marcia @ Rose' }).ownerName).toBeTruthy();
    expect(proposeChangeErrors({ ...own, ownerKind: 'ORGANIZATION', ownerName: 'Pitons Holdings (2019) Ltd' })).toEqual({});
  });

  it('shows reviewers plain text instead of raw record data', () => {
    expect(changeValueText({ value_text: '14 Bridge Street' })).toBe('14 Bridge Street');
    expect(changeValueText(null)).toBe('—');
    expect(changeValueText({ owner_name: 'Pitons Holdings Ltd', owner_kind: 'ORGANIZATION', economic_interest_percentage: '40', voting_rights_percentage: '40' }))
      .toBe('Pitons Holdings Ltd (organisation), economic 40%, voting 40%');
  });

  it('keeps the server as the boundary: evidence, own institution, conflicts and one apply routine', () => {
    expect(migration).toMatch(/A supporting document is required/);
    expect(migration).toMatch(/v_path NOT LIKE _entity_id::text \|\| '\/%'/);
    expect(migration).toMatch(/sec_is_internal_user\(auth\.uid\(\)\) AND public\.has_permission\(auth\.uid\(\), 'entity_structure', 'propose'\)\)\s+OR public\.wb_membership_capability\(_entity_id, 'submit_structural_form'\)/);
    expect(migration).toMatch(/above 100%%/);
    expect(migration).toMatch(/circular ownership/);
    expect(migration).toMatch(/RAISE EXCEPTION 'Ownership conflict: %'/);
    // Apply from the review screen goes through the routine that writes every change type.
    expect(migration).toMatch(/v_action = 'apply' THEN\s+PERFORM public\.wb_require\('entity_structure','approve'\);\s+RETURN public\.apply_entity_change_set/);
    expect(migration).toMatch(/v_action text := lower\(btrim/);
    // A named owner is created only on application, never by the proposal.
    expect(migration).toMatch(/entity_change_resolve_owner_party\(v_cs\.entity_id, v_pv, true\)/);
    expect(migration).toMatch(/REVOKE ALL ON FUNCTION public\.entity_change_resolve_owner_party\(uuid, jsonb, boolean\) FROM PUBLIC, anon, authenticated/);
  });
});
