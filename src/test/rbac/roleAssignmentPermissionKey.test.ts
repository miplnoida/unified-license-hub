import { describe, expect, it } from 'vitest';
import { readdirSync, readFileSync, statSync, existsSync } from 'node:fs';
import { join } from 'node:path';

/**
 * Owner decision (2 Dec 2026): assigning and removing roles is authorised by the
 * dedicated `role_management.assign_role` permission. `role_management.assign`
 * is a retired alias and `role_management.assign_permissions` only covers
 * editing what a role contains. No path may check a different key.
 */
const LEGACY_ASSIGN = /['"]role_management['"]\s*,\s*['"]assign['"]/;
const SELF = 'roleAssignmentPermissionKey.test.ts';

function files(dir: string, out: string[] = []): string[] {
  if (!existsSync(dir)) return out;
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) {
      if (name === 'node_modules' || name === 'integrations') continue;
      files(p, out);
    } else if (/\.(ts|tsx)$/.test(name) && name !== SELF) {
      out.push(p);
    }
  }
  return out;
}

describe('role assignment permission key', () => {
  it('no screen or backend function checks the retired role_management.assign key', () => {
    const offenders = [...files('src'), ...files('supabase/functions')]
      .filter((p) => LEGACY_ASSIGN.test(readFileSync(p, 'utf8')));
    expect(offenders).toEqual([]);
  });

  it('the prepared role-authority package authorises assignment with assign_role only', () => {
    const sql = readFileSync('.lovable/reviews/e4-b2/sql/v3/s2-role-authority.sql', 'utf8');
    expect(LEGACY_ASSIGN.test(sql)).toBe(false);
    const checks = sql.match(/'role_management',\s*'[a-z_]+'\)/g) ?? [];
    expect(checks.length).toBeGreaterThanOrEqual(3);
    expect(new Set(checks)).toEqual(new Set(["'role_management', 'assign_role')"]));
  });
});
