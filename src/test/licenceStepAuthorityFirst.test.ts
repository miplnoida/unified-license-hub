/**
 * DEF-E3-74 — the licence action step checks the caller's authority before it
 * reads any licence state, and uses the same authority rule as the executor.
 */
import { describe, it, expect } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { resolve } from 'node:path';

const DRIZZLE = resolve(__dirname, '../../drizzle/migrations');
const SUPABASE = resolve(__dirname, '../../supabase/migrations');

function latest(dir: string, ...needles: string[]): string {
  const files = readdirSync(dir).filter((f) => f.endsWith('.sql')).sort().reverse();
  for (const f of files) {
    const sql = readFileSync(resolve(dir, f), 'utf-8');
    if (needles.every((n) => sql.includes(n))) return sql;
  }
  throw new Error(`Migration containing ${needles.join(' + ')} not found`);
}

/** The permission branches, from the first action list to the fallback permission. */
function authorityBlock(sql: string, from: number): string {
  const start = sql.indexOf("IF _action_key IN ('IMPOSE_CONDITION','VARY_CONDITION','SATISFY_CONDITION') THEN\n    PERFORM", from);
  const end = sql.indexOf("'workflow_action');", start);
  expect(start).toBeGreaterThan(-1);
  expect(end).toBeGreaterThan(start);
  return sql.slice(start, end).replace(/\s+/g, ' ');
}

describe('licence action step refuses unauthorised callers before reading state', () => {
  const fix = latest(DRIZZLE, 'FUNCTION public.license_lifecycle_action_require_authority', 'FUNCTION public.license_lifecycle_step');
  const step = fix.slice(fix.indexOf('FUNCTION public.license_lifecycle_step'));

  it('checks authority before the available-actions (state) lookup', () => {
    const authority = step.indexOf('license_lifecycle_action_require_authority(_action_key)');
    const state = step.indexOf('license_lifecycle_available_actions(_license_id)');
    expect(authority).toBeGreaterThan(-1);
    expect(state).toBeGreaterThan(authority);
    expect(step.indexOf('INVALID_FROM_STATE')).toBeGreaterThan(authority);
  });

  it('uses the same permission per action as the executor', () => {
    const executor = latest(SUPABASE, 'CREATE OR REPLACE FUNCTION public.license_lifecycle_action(', "'workflow_action');");
    const executorBlock = authorityBlock(executor, executor.indexOf('FUNCTION public.license_lifecycle_action('));
    expect(authorityBlock(fix, 0)).toBe(executorBlock);
    const adverse = (sql: string) => /adverse := _action_key IN \(([^)]*)\)/.exec(sql)?.[1].replace(/\s+/g, '');
    expect(adverse(fix)).toBeTruthy();
    expect(adverse(fix)).toBe(adverse(executor.slice(executor.indexOf('FUNCTION public.license_lifecycle_action('))));
  });

  it('the authority helper is not callable from the browser', () => {
    expect(fix).toMatch(/REVOKE ALL ON FUNCTION public\.license_lifecycle_action_require_authority\(text\) FROM PUBLIC, anon, authenticated/);
  });
});
