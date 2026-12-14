import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import {
  hasPrimaryFromStatus,
  secondPrimaryRefusal,
} from '../../../supabase/functions/create-web-user/primaryUserRule';

// DEF-E4-26 (owner decision): only one active Primary User is permitted per institution.
// Who holds the position is answered by entity_primary_user_status_internal (dated link /
// membership test); the dated cases themselves are proven against the database in
// .lovable/reviews/licensing/verify-primary-user-rule-alignment.sql.
const HAS = { has_primary: true, primary_count: 1 };
const NONE = { has_primary: false, primary_count: 0 };

describe('one active Primary User per institution (DEF-E4-26)', () => {
  it('refuses a second Primary User when the routine reports a current holder', () => {
    expect(secondPrimaryRefusal('primary', HAS)?.code).toBe('PRIMARY_USER_EXISTS');
  });

  it('allows the first Primary User of an institution', () => {
    expect(secondPrimaryRefusal('primary', NONE)).toBeNull();
  });

  it('allows a Primary User where the only link is active but expired, or the user was ended', () => {
    // The routine answers "none" for both; the rule must not add its own counting on top.
    expect(secondPrimaryRefusal('primary', { has_primary: false, primary_count: 0, checked_at: 'x' })).toBeNull();
  });

  it('allows a Secondary User whatever the Primary User status is', () => {
    expect(secondPrimaryRefusal('secondary', HAS)).toBeNull();
    expect(secondPrimaryRefusal('secondary', null)).toBeNull();
  });

  it('refuses, without guessing, when the status cannot be read', () => {
    for (const bad of [null, undefined, {}, { has_primary: 'false' }, 'none']) {
      expect(hasPrimaryFromStatus(bad)).toBeNull();
      expect(secondPrimaryRefusal('primary', bad)?.code).toBe('PRIMARY_USER_CHECK_FAILED');
    }
  });

  it('create-web-user asks the shared routine and no longer counts rows itself', () => {
    const src = readFileSync('supabase/functions/create-web-user/index.ts', 'utf8');
    const rule = readFileSync('supabase/functions/create-web-user/primaryUserRule.ts', 'utf8');
    expect(src).toContain("rpc('entity_primary_user_status_internal'");
    expect(src).not.toContain('activePrimaryUserIds');
    expect(rule).not.toMatch(/is_active|effective_to/);
    // the check runs before any account is created
    expect(src.indexOf('entity_primary_user_status_internal')).toBeLessThan(src.indexOf('auth.admin.createUser'));
  });
});
