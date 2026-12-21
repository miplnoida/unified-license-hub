import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const read = (p: string) => readFileSync(join(process.cwd(), p), 'utf8');

describe('Fit & Proper committee Add Member list', () => {
  it.each(['src/pages/fpa/FpaCommittee.tsx', 'src/pages/admin/FpCommittees.tsx'])(
    '%s offers only people the server would accept',
    (file) => {
      const src = read(file);
      expect(src).toContain('fpCommitteeEligibleMembers(');
      expect(src).not.toMatch(/from\('profiles'\)\s*\.select\('id, full_name, email'\)/);
    },
  );
});

describe('declaration invitation access', () => {
  const sql = read('drizzle/migrations/0152_fp_invitation_access_and_eligible_committee_members.sql');
  it('every invitation rule uses the shared permission-and-regulator check', () => {
    const policies = sql.split('CREATE POLICY').slice(1);
    expect(policies).toHaveLength(3);
    for (const p of policies) {
      expect(p).toContain('public.fp_invitation_access(auth.uid(), individual_id, assessment_id');
      expect(p).not.toContain('has_role(');
    }
  });
  it('reading needs view and writing needs edit', () => {
    expect(sql).toMatch(/FOR SELECT[\s\S]*?'view'\)\)/);
    expect(sql).toMatch(/FOR INSERT[\s\S]*?'edit'\)\)/);
    expect(sql).toMatch(/FOR UPDATE[\s\S]*?'edit'\)\)[\s\S]*?'edit'\)\)/);
  });
});
