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

  it('limits institution structure and request access to a current own-institution membership', () => {
    const m = sql('0157_institution_users_own_structure_and_requests.sql');
    expect(m).toMatch(/public\.sec_is_internal_user\(v_uid\)[\s\S]*public\.entity_membership_current\(m\.status, m\.effective_from, m\.effective_to\)/);
    expect(m).toMatch(/public\.sec_is_internal_user\(auth\.uid\(\)\)[\s\S]*public\.wb_membership_capability/);
    expect(m).toMatch(/'regulator_id', public\.entity_reporting_regulator\(_entity_id\)::text/);
    expect(m).toMatch(/ALTER POLICY "regulatory requests readable"[\s\S]*public\.wb_entity_member\(entity_id\)/);
  });

  it('requires submission and review before a regulatory request can be approved', () => {
    const m = sql('0158_regulatory_request_workflow_state_order.sql');
    expect(m).toContain('Only submitted requests can be reviewed');
    expect(m).toContain('Only requests under review can be approved');
    expect(m).toContain('Only approved requests can be closed');
  });

  it('updates a matching display name after a legal-name change without replacing a trading name', () => {
    const m = sql('0159_legal_name_change_updates_matching_display_name.sql');
    expect(m).toMatch(/BEFORE UPDATE OF legal_name ON public\.organizations/);
    expect(m).toMatch(/OLD\.display_name IS NULL OR OLD\.display_name = OLD\.legal_name/);
    expect(m).toMatch(/NEW\.display_name := NEW\.legal_name/);
  });

  it('lets staff read registration records only with the registration view permission', () => {
    const m = sql('0162_registrations_read_requires_registration_permission.sql');
    expect(m).toMatch(/FOR SELECT TO authenticated/);
    expect(m).toMatch(/sec_is_internal_user\(\(select auth\.uid\(\)\)\)\s+AND public\.has_permission\(\(select auth\.uid\(\)\), 'registration_management', 'view'\)/);
    expect(m).not.toMatch(/has_role\(/);
  });
});
