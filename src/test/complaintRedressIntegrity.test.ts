import { describe, it, expect } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

/**
 * T15-03-B: redress completion and verification stay separate, an item belongs to one complaint,
 * and outcome/redress records are readable only where the complaint is.
 */
const sql = readFileSync(resolve(process.cwd(), 'drizzle/migrations/0295_m15_redress_integrity_and_complaint_scope.sql'), 'utf8');
const body = (fn: string) => {
  const start = sql.indexOf(`FUNCTION public.${fn}(`);
  expect(start).toBeGreaterThan(-1);
  return sql.slice(start, sql.indexOf('$function$;', start));
};

describe('complaint redress rules', () => {
  it('saving a redress item never completes, verifies or cancels it', () => {
    const save = body('complaint_redress_save');
    expect(save).toContain("v_status IN ('PLANNED','IN_PROGRESS') AND r.status IN ('PLANNED','IN_PROGRESS')");
    expect(save).toContain("RAISE EXCEPTION 'redress_status_not_allowed'");
    expect(save).not.toContain("status = coalesce(nullif(_payload->>'status',''), status)");
  });

  it('an existing item is edited only through its own complaint, and access is checked on that complaint', () => {
    const save = body('complaint_redress_save');
    const mismatch = save.indexOf('v_cid <> v_item_cid');
    const guard = save.indexOf("PERFORM public.mc03_guard(v_cid,'edit')");
    expect(mismatch).toBeGreaterThan(-1);
    expect(save).toContain('v_cid := v_item_cid;');
    expect(guard).toBeGreaterThan(mismatch);
  });

  it('verification is refused for the officer who recorded completion, with no Super Administrator exception', () => {
    const verify = body('complaint_redress_verify');
    expect(verify).toContain('r.completed_by = auth.uid()');
    expect(verify).not.toMatch(/is_super_admin/);
  });

  it('a verified or cancelled item cannot be cancelled', () => {
    expect(body('complaint_redress_cancel')).toContain("IF r.status IN ('VERIFIED','CANCELLED') THEN RAISE EXCEPTION 'redress_locked'");
  });

  it.each(['complaint_redress', 'complaint_outcomes', 'complaint_closure_reviews', 'complaint_reconsiderations'])(
    '%s is readable only where its complaint is readable',
    (table) => {
      expect(sql).toContain(`CREATE POLICY "${table}_follow_complaint_scope" ON public.${table} AS RESTRICTIVE FOR SELECT TO authenticated`);
      expect(sql).toContain(`USING (EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = ${table}.complaint_id));`);
    },
  );
});
