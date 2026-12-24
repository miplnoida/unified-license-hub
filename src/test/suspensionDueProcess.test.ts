/**
 * F06-06 — a licence is suspended or reinstated only through the notice and
 * review steps, and dates can never remove the company's chance to respond.
 */
import { describe, it, expect } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { stepErrorMessage } from '@/lib/licenseStepBlockers';

const DIR = resolve(__dirname, '../../drizzle/migrations');
const latest = (name: string) => {
  const file = readdirSync(DIR).filter((f) => f.endsWith('.sql')).sort().reverse()
    .find((f) => readFileSync(resolve(DIR, f), 'utf-8').includes(`FUNCTION public.${name}(`))!;
  const sql = readFileSync(resolve(DIR, file), 'utf-8');
  const start = sql.indexOf(`FUNCTION public.${name}(`);
  return sql.slice(start, sql.indexOf('$function$;', start));
};

describe('suspension and reinstatement due process', () => {
  const step = latest('license_lifecycle_step');

  it('refuses a response deadline that is not after today', () => {
    expect(step).toMatch(/_action_key = 'ISSUE_NOTICE'[\s\S]{0,160}<= current_date THEN\s+RAISE EXCEPTION 'REPRESENTATION_DEADLINE_INVALID'/);
  });

  it('refuses a future received date and a future reinstatement date', () => {
    expect(step).toMatch(/'RECORD_REPRESENTATION'[\s\S]{0,160}> current_date THEN\s+RAISE EXCEPTION 'RECEIVED_DATE_INVALID'/);
    expect(step).toMatch(/_action_key = 'REINSTATE'[\s\S]{0,160}> current_date THEN\s+RAISE EXCEPTION 'EFFECTIVE_DATE_INVALID'/);
  });

  it('makes every check before the step is carried out', () => {
    const run = step.indexOf('public.license_lifecycle_action(_license_id');
    for (const code of ['REPRESENTATION_DEADLINE_INVALID', 'RECEIVED_DATE_INVALID', 'EFFECTIVE_DATE_INVALID']) {
      expect(step.indexOf(code)).toBeGreaterThan(-1);
      expect(step.indexOf(code)).toBeLessThan(run);
    }
  });

  it('accepts only files the officer uploaded for the same licence', () => {
    const docs = latest('license_representation_documents');
    expect(docs).toContain('f.uploaded_by = auth.uid()');
    expect(docs).toContain('f.entity_id = _license_id::text');
  });

  it('shows a company the outcomes but not the review steps', () => {
    const visible = latest('license_action_visible_to_institution');
    for (const shown of ["'suspend'", "'reinstate'"]) expect(visible).toContain(shown);
    for (const internal of ['complete_evidence_review', 'record_representation', 'begin_suspension']) expect(visible).not.toContain(internal);
  });

  it('refuses an officer whose access does not cover the licence, before anything is read or changed', () => {
    const scope = step.indexOf('NOT public.can_read_license(auth.uid(), _license_id)');
    expect(scope).toBeGreaterThan(step.indexOf('license_lifecycle_action_require_authority(_action_key)'));
    expect(scope).toBeLessThan(step.indexOf('license_apply_due_status_change(_license_id)'));
  });

  it('has no other route that writes a licence status', () => {
    const route = readFileSync('supabase/functions/perform-license-action/index.ts', 'utf-8');
    expect(route).not.toMatch(/\.from\(|\.update\(|\.insert\(/);
    expect(route).toContain('DUE_PROCESS_REQUIRED');
  });

  it('tells the officer what stops the step, in words', () => {
    expect(stepErrorMessage({
      message: 'BLOCKED',
      details: '[{"key":"REPRESENTATION_WINDOW_OPEN","label":"Representation period closes 07 Jan 2027"}]',
    })).toBe('Representation period closes 07 Jan 2027');
  });
});
