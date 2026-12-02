import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8');

// DEF-E4-20: the sign-up routine gives every new account the public default, so the
// account-creating functions must stamp the trusted account type and role themselves,
// after the account exists, and only with values they control.
describe('trusted account labels are stamped by the provisioning functions (DEF-E4-20)', () => {
  it('create-web-user stamps an allowed account type after creating the account', () => {
    const src = read('supabase/functions/create-web-user/index.ts');
    const created = src.indexOf('auth.admin.createUser');
    const stamp = src.indexOf('updates.user_type');
    expect(created).toBeGreaterThan(-1);
    expect(stamp).toBeGreaterThan(created);
    expect(src).toMatch(/\['primary', 'secondary', 'employee'\]\.includes\(String\(user_type\)\)/);
  });

  it('approve-pre-licensee stamps Primary User type and role after creating the account', () => {
    const src = read('supabase/functions/approve-pre-licensee/index.ts');
    const created = src.indexOf('auth.admin.createUser');
    expect(created).toBeGreaterThan(-1);
    expect(src.slice(created)).toMatch(/role: "licensee_primary",\s*user_type: "primary",\s*\}\)\.eq\("id", newUser\.user\.id\)/);
  });

  it('both functions mark the account as server-provisioned', () => {
    for (const f of ['create-web-user', 'approve-pre-licensee']) {
      expect(read(`supabase/functions/${f}/index.ts`)).toContain('olras_provisioned: true');
    }
  });
});
