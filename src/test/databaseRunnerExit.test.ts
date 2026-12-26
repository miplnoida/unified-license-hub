import { afterEach, describe, expect, it } from 'vitest';
import { mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { spawnSync } from 'node:child_process';
const dirs: string[] = [];
afterEach(() => dirs.splice(0).forEach(dir => rmSync(dir, { recursive: true, force: true })));
function run(output: string, code = 0) {
  const dir = mkdtempSync(join(tmpdir(), 'database-runner-')); dirs.push(dir);
  writeFileSync(join(dir, 'psql'), `#!/usr/bin/env bash\nprintf '%s\\n' '${output.replaceAll("'", "'\\''")}'\nexit ${code}\n`, { mode: 0o755 });
  const file = join(dir, 'case.sql'); writeFileSync(file, 'SELECT plan(2);');
  return spawnSync('bash', ['scripts/run-pgtap.sh', file], { env: { ...process.env, PATH: `${dir}:${process.env.PATH}`, PGHOST: dir, SUPABASE_DB_URL: 'postgres://unused@remote.invalid/database' }, encoding: 'utf8' });
}
describe('database verification never reports failures as successful', () => {
  it('accepts a complete passing TAP plan', () => expect(run('1..2\nok 1 - first\nok 2 - second').status).toBe(0));
  it('rejects a failed assertion even when psql exits successfully', () => expect(run('1..2\nok 1 - first\nnot ok 2 - second').status).toBe(1));
  it('rejects incomplete plans', () => expect(run('1..2\nok 1 - first').status).toBe(1));
  it('rejects SQL errors and nonzero psql exits', () => {
    expect(run('ERROR: permission denied', 0).status).toBe(1);
    expect(run('connection failed', 2).status).toBe(1);
  });
  it('refuses database fixtures on a remote host before invoking psql', () => {
    const result = spawnSync('bash', ['scripts/run-pgtap.sh', 'case.sql'], { env: { ...process.env, PGHOST: 'remote.invalid' }, encoding: 'utf8' });
    expect(result.status).toBe(2);
    expect(result.stderr).toContain('isolated local database');
  });
});