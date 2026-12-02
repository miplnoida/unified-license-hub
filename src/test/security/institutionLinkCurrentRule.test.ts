import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

// DEF-E4-22: every access routine that decides institution access from a link or a
// membership must use the shared "current" rule, so ended, expired or future-dated
// records never grant access. Checked against the reviewed S16 statement.
const sql = readFileSync(resolve(process.cwd(), '.lovable/reviews/e4-b2/sql/v5/s16-institution-access-integrity.sql'), 'utf8');
const body = (name: string) => {
  const start = sql.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);
  expect(start, name).toBeGreaterThan(-1);
  const next = sql.indexOf('CREATE OR REPLACE FUNCTION public.', start + 10);
  return sql.slice(start, next === -1 ? undefined : next);
};

const LINK = ['can_read_fp_licensee', 'can_read_prudential_entity', 'can_access_review_entity', 'compliance_return_can_file',
  'prudential_visible_entities', 'is_prudential_action_entity_user', 'finalize_complaint_with_attachments', 'is_primary_user_of',
  'external_user_entity_ids', 'can_read_license', 'entity_external_read_access', 'can_read_return_filed_row'];
const MEMBERSHIP = ['compliance_return_can_file', 'application_draft_save', 'create_application_draft', 'entity_license_entitlements',
  'entity_structure_can_view', 'entity_structure_overview', 'set_application_establishment_target', 'withdraw_application',
  'wb_entity_member', 'wb_membership_capability', 'entity_membership_capability', 'sec_user_memberships',
  'post_license_fp_overview', 'entity_access_is_member', 'entity_self_profile'];

describe('institution access uses the shared current-link rule (DEF-E4-22)', () => {
  it.each(LINK)('%s tests institution links through entity_link_current', (name) => {
    expect(body(name)).toContain('public.entity_link_current(');
  });
  it.each(MEMBERSHIP)('%s tests memberships through entity_membership_current', (name) => {
    expect(body(name)).toContain('public.entity_membership_current(');
  });
  it('the shared rules require active/approved, started and not ended', () => {
    expect(body('entity_link_current')).toMatch(/_start <= now\(\)[\s\S]*_end > now\(\)/);
    expect(body('entity_membership_current')).toMatch(/'APPROVED'[\s\S]*_from <= now\(\)[\s\S]*_to > now\(\)/);
  });
});
