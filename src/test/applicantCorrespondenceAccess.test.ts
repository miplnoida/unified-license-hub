import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';

const migration = readFileSync('drizzle/migrations/0119_applicant_own_application_correspondence.sql', 'utf8');
const replyCommand = readFileSync('supabase/migrations/20260803073418_7455f5ef-7160-42f1-90f3-5d3bc92e1ff4.sql', 'utf8');

describe('applicant own-application correspondence access', () => {
  it('requires a real application ID owned by the applicant, not a typed reference', () => {
    expect(migration).toContain('a.id = t.source_id');
    expect(migration).toContain("t.source_type = 'application'");
    expect(migration).toContain('a.applicant_id = _user_id');
    expect(migration).not.toContain('a.application_number = t.source_reference');
  });

  it('keeps unlicensed applicants out of institution-wide and internal-only threads', () => {
    expect(migration).toContain('t.is_entity_facing = true');
    expect(migration).toContain('SELECT 1 FROM public.pre_license_users u');
    expect(migration).toContain('public.user_licensee_id(_user_id) IS NULL');
  });

  it('uses the same boundary in the work queue, secondary feed and row-level read policy', () => {
    // Queue rows, feed rows and the feed total all use the same boundary.
    expect(migration.match(/WHERE public\.correspondence_thread_visible\(t\.id, v_user\)/g)).toHaveLength(3);
    expect(migration).toContain('FOR SELECT TO authenticated USING');
    expect(migration).toContain('a.id = source_id');
    expect(migration).toContain('a.applicant_id = auth.uid()');
    expect(migration.match(/SELECT 1 FROM public\.applications a WHERE a\.applicant_id = v_user/g)).toHaveLength(2);
  });

  it('retains server-side visibility and internal-note checks on replies', () => {
    expect(replyCommand).toContain('public.correspondence_thread_visible(_thread_id, v_user)');
    expect(replyCommand).toContain('IF v_t.is_entity_facing = false THEN RAISE EXCEPTION');
    expect(replyCommand).toContain("ELSE 'external_inbound' END");
  });
});
