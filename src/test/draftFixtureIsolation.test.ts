import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';

/**
 * Invented staff, test sign-ins and journey records live only in db/snapshots, which is applied by hand in
 * a draft. Database changes reach the live app on acceptance and db/seed.sql is replayed into every new
 * draft, so neither may ever carry them.
 */
const root = process.cwd();
const fixtureId = /00000000-0000-4000-8000-0000000(?:00(?:1\d\d|2\d\d|3\d\d|9a\d)|014\w\w|015\w\w)/;
const testSignIn = /DraftDemo!2026/;

const statements = (sql: string) => sql.split('\n').filter((l) => !/^\s*--/.test(l)).join('\n');

describe('draft fixtures stay out of the live app', () => {
  const dir = join(root, 'drizzle/migrations');
  const changes = readdirSync(dir).filter((f) => f.endsWith('.sql'));

  it('no recorded database change creates a test account, fixture record or test password', () => {
    expect(changes.length).toBeGreaterThan(300);
    const offenders = changes.filter((f) => {
      const sql = statements(readFileSync(join(dir, f), 'utf8'));
      return fixtureId.test(sql) || testSignIn.test(sql) || /INSERT\s+INTO\s+auth\.(users|identities)/i.test(sql);
    });
    expect(offenders).toEqual([]);
  });

  it('the automatically replayed example data holds the demo account only', () => {
    const seed = statements(readFileSync(join(root, 'db/seed.sql'), 'utf8'));
    expect(seed).not.toMatch(/qa\.olras\.invalid/);
    expect(seed).not.toMatch(fixtureId);
    const accounts = seed.match(/INSERT INTO auth\.users/gi) ?? [];
    expect(accounts).toHaveLength(1);
  });

  it('the staff-sector fixture file refuses to load outside an example-data draft', () => {
    const pack = readFileSync(join(root, 'db/snapshots/09-staff-sector-journeys.sql'), 'utf8');
    const guard = pack.slice(0, pack.indexOf('CREATE TEMP TABLE'));
    expect(guard).toMatch(/is_production_environment\(\)/);
    expect(guard).toMatch(/RAISE EXCEPTION/);
  });
});
