/**
 * DEF-E3-71 (owner decision 2026-12-21) — a suspension given a future effective
 * date keeps the licence in its status until that date; a suspension dated
 * today takes effect at once.
 */
import { describe, it, expect } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { resolve } from 'node:path';

const DIR = resolve(__dirname, '../../drizzle/migrations');
const file = readdirSync(DIR).filter((f) => f.endsWith('.sql')).sort().reverse()
  .find((f) => readFileSync(resolve(DIR, f), 'utf-8').includes('FUNCTION public.license_apply_due_status_change'));
const sql = readFileSync(resolve(DIR, file!), 'utf-8');
const body = (name: string) => {
  const start = sql.indexOf(`FUNCTION public.${name}(`);
  expect(start).toBeGreaterThan(-1);
  return sql.slice(start, sql.indexOf('$function$;', sql.indexOf('AS $function$', start)));
};

describe('future-dated licence suspension', () => {
  const executor = body('license_lifecycle_action');

  it('leaves the status unchanged when the effective date is after today', () => {
    expect(executor).toContain("IF v_effective > current_date THEN v_pending_status := 'suspended'; new_status := NULL; END IF;");
    // The status is written only for an immediate change; the plan is stored separately.
    expect(executor).toMatch(/IF new_status IS NOT NULL AND new_status <> old_status THEN\s+UPDATE public\.licenses SET status = new_status/);
    expect(executor).toMatch(/IF v_pending_status IS NOT NULL THEN\s+UPDATE public\.licenses SET pending_status = v_pending_status, pending_status_effective_date = v_effective/);
  });

  it('records the decision as a suspension even though the licence is not yet suspended', () => {
    expect(executor).toContain('old_status, COALESCE(new_status, v_pending_status, old_status),');
  });

  it('clears the plan whenever the status really changes', () => {
    expect(executor).toMatch(/SET status = new_status, pending_status = NULL, pending_status_effective_date = NULL,\s+pending_decision_id = NULL/);
  });

  const apply = body('license_apply_due_status_change');

  it('applies the suspension only once its date has arrived and only from an in-force status', () => {
    expect(apply).toContain('l.pending_status_effective_date <= current_date');
    expect(apply).toContain("rec.pending_status = 'suspended' AND rec.status IN ('active','restricted')");
    expect(apply).toContain("SET status = 'suspended', pending_status = NULL");
    expect(apply).toContain("'suspension_took_effect'");
    expect(apply).toContain("notification_enqueue_event('license.suspended'");
  });

  it('cannot be run from a browser', () => {
    expect(sql).toMatch(/REVOKE ALL ON FUNCTION public\.license_apply_due_status_change\(uuid\) FROM PUBLIC, anon, authenticated/);
  });

  it('is applied by the daily check and before an officer acts, after the authority check', () => {
    expect(body('mark_expired_licenses')).toContain('PERFORM public.license_apply_due_status_change(NULL);');
    const step = body('license_lifecycle_step');
    const authority = step.indexOf('license_lifecycle_action_require_authority(_action_key)');
    const due = step.indexOf('license_apply_due_status_change(_license_id)');
    const state = step.indexOf('license_lifecycle_available_actions(_license_id)');
    expect(authority).toBeGreaterThan(-1);
    expect(due).toBeGreaterThan(authority);
    expect(state).toBeGreaterThan(due);
  });

  it('tells the institution a suspension is scheduled rather than already in force', () => {
    const notice = body('trg_license_decision_institution_notice');
    expect(notice).toContain("WHEN NEW.effective_date > current_date THEN 'license.suspension_scheduled'");
    expect(notice).toContain("ELSE 'license.suspended' END");
  });

  it('shows the planned suspension on the licence', () => {
    const view = body('license_case');
    expect(view).toContain("'pending_status', l.pending_status,");
    expect(view).toContain("'pending_status_effective_date', l.pending_status_effective_date,");
  });
});
