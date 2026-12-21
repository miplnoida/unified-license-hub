import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

// Contract regression for the owner-approved item 1. Live persona checks are
// recorded in the functional tracker; no frontend test contacts the database.
const sql = readFileSync(resolve(__dirname,
  '../../drizzle/migrations/0136_s17_internal_staff_returns_and_memberships.sql'), 'utf8');

describe('S17 staff-only fallback and membership policies', () => {
  it('requires internal standing and returns permission together', () => {
    expect(sql).toMatch(/IF public\.sec_is_internal_user\(auth\.uid\(\)\)\s+AND public\.has_permission\(auth\.uid\(\), 'returns_management', _action\) THEN RETURN/);
    expect(sql).toContain("RAISE EXCEPTION 'Not authorised for returns %'");
  });

  it('keeps own-membership reads while restricting the other-record branch', () => {
    const read = sql.split('ALTER POLICY eum_read_own_or_internal')[1].split('ALTER POLICY eum_manage')[0];
    expect(read).toMatch(/user_id = auth\.uid\(\) OR \(public\.sec_is_internal_user\(auth\.uid\(\)\) AND public\.sec_has_permission/);
  });

  it('requires internal standing for both management predicates and keeps self-change protection', () => {
    const manage = sql.split('ALTER POLICY eum_manage')[1];
    for (const clause of manage.split('WITH CHECK')) {
      expect(clause).toContain('public.sec_is_internal_user(auth.uid()) AND public.sec_has_permission');
      expect(clause).toContain('user_id <> auth.uid() OR public.is_super_admin(auth.uid())');
    }
  });
});