import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { safeAuthErrorMessage } from '@/contexts/AuthContext';
import { DEACTIVATED_NOTICE } from '@/lib/accountActiveGate';

const sql = (n: string) => readFileSync(resolve(__dirname, '../../drizzle/migrations/' + n), 'utf8');
const src = (p: string) => readFileSync(resolve(__dirname, '..', p), 'utf8');

describe('Modules 02–03 certification rules', () => {
  it('tells a deactivated user their account is deactivated, not "banned"', () => {
    expect(safeAuthErrorMessage('User is banned', 400)).toBe(DEACTIVATED_NOTICE);
    expect(safeAuthErrorMessage('Invalid login credentials', 400)).toBe('Invalid login credentials');
  });

  it('ends a removed user\'s remaining institution link when their membership is revoked', () => {
    const m = sql('0153_removed_institution_user_loses_institution_access.sql');
    expect(m).toMatch(/AFTER UPDATE OF status ON public\.entity_user_memberships/);
    expect(m).toMatch(/UPDATE public\.entity_user_access SET is_active = false/);
    expect(m).toMatch(/UPDATE public\.profiles SET licensee_id = v_other/);
    // A Primary User link changes only through Primary User replacement.
    expect(m).toMatch(/access_type = 'primary_user' AND a\.is_active\) THEN\s+RETURN 'kept_primary_link'/);
    expect(m).toMatch(/REVOKE ALL ON FUNCTION public\.entity_secondary_access_end_internal/);
  });

  it('lets an approved Primary User change take effect through the replacement routine only', () => {
    const lifted = sql('0154_primary_user_change_enabled.sql');
    expect(lifted).not.toMatch(/PRIMARY_USER_REPLACEMENT_SUSPENDED/);
    const decide = sql('0155_primary_user_change_request_applies.sql');
    expect(decide).toMatch(/ELSIF r\.request_type = 'PRIMARY_USER_CHANGE' THEN[\s\S]*entity_primary_user_replace_internal/);
    // maker-checker stays
    expect(decide).toMatch(/The reviewing officer cannot also decide/);
  });

  it('treats company-form words as noise when matching institution names', () => {
    const m = sql('0156_entity_matching_ignores_company_form_words.sql');
    expect(m).toMatch(/LIMITED\|LTD\|INCORPORATED\|INC\|CORPORATION\|CORP\|COMPANY\|CO\|PLC\|LLC\|LLP\|THE/);
    expect(m).toMatch(/public\.entity_name_match_key\(COALESCE\(o\.legal_name, l\.name\)\) = v_name_norm THEN 80/);
  });

  it('shows the supervisor approval on a matching case by the permission the server enforces', () => {
    const page = src('pages/licensing/EntityResolutionDetail.tsx');
    expect(page).toMatch(/<GuardedButton module="entity_resolution" action="approve"/);
  });

  it('does not send a user to a colleague\'s request they cannot open', () => {
    const page = src('pages/NewPostLicenseApplication.tsx');
    expect(page).toMatch(/Another user of your institution already has an open request/);
  });
});
