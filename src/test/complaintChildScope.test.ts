import { describe, it, expect } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { resolve } from 'node:path';

/**
 * DEF-E3-256 / DEF-E3-257: complaint child records and complaint routines follow the complaint's own
 * access rule, and staff without a portfolio stay inside their authorised regulators.
 */
const dir = resolve(process.cwd(), 'drizzle/migrations');
const read = (suffix: string) => {
  const file = readdirSync(dir).find((f) => f.endsWith(suffix));
  expect(file).toBeTruthy();
  return readFileSync(resolve(dir, file as string), 'utf8');
};
const children = read('_m15_complaint_children_follow_complaint_scope.sql');
const actions = read('_m15_complaint_actions_and_list_follow_complaint_scope.sql');
const body = (sql: string, fn: string) => {
  const start = sql.indexOf(`FUNCTION public.${fn}(`);
  expect(start).toBeGreaterThan(-1);
  return sql.slice(start, sql.indexOf('$function$;', start));
};

describe('complaint child records follow the complaint', () => {
  it.each([
    'complaint_allegations', 'complaint_allegation_history', 'complaint_evidence', 'complaint_correspondence',
    'complaint_investigation_plans', 'complaint_investigation_tasks', 'complaint_intake_details', 'complaint_parties',
    'complaint_respondents', 'complaint_contact_preferences', 'complaint_jurisdiction_assessments',
    'complaint_jurisdiction_factors', 'complaint_jurisdiction_info_requests', 'complaint_vulnerability_assessments',
    'complaint_triage_evaluations', 'complaint_referrals', 'complaint_representations', 'complaint_representation_events',
    'complaint_rfis', 'complaint_escalation_cases', 'complaint_escalation_log',
  ])('%s carries a restrictive rule for reads and changes', (table) => {
    expect(children).toContain(
      `CREATE POLICY ${table}_follow_complaint_scope ON public.${table} AS RESTRICTIVE FOR ALL TO authenticated\n  USING (public.complaint_child_row_allowed(complaint_id))\n  WITH CHECK (public.complaint_child_row_allowed(complaint_id));`,
    );
  });

  it('records two steps away resolve to their complaint', () => {
    for (const [table, kind, col] of [
      ['complaint_evidence_allegations', 'evidence', 'evidence_id'],
      ['complaint_representation_allegations', 'representation', 'representation_id'],
      ['complaint_rfi_allegations', 'rfi', 'rfi_id'],
      ['complaint_rfi_items', 'rfi', 'rfi_id'],
      ['complaint_rfi_responses', 'rfi_item', 'rfi_item_id'],
    ]) {
      expect(children).toContain(
        `ON public.${table} AS RESTRICTIVE FOR ALL TO authenticated\n  USING (public.complaint_child_row_allowed(public.complaint_id_for('${kind}', ${col})))`,
      );
    }
  });

  it('the row rule limits staff only, so complainant and institution rules are untouched', () => {
    const rule = body(children, 'complaint_child_row_allowed');
    expect(rule).toContain('NOT public.is_internal_staff(auth.uid())');
    expect(rule).toContain('public.complaint_caller_can_read(_complaint_id)');
  });
});

describe('staff without a portfolio stay inside their regulators', () => {
  const scope = body(children, 'complaint_read_within_portfolio');
  it('no applicable portfolio falls back to authorised regulators, never to unrestricted', () => {
    expect(scope).toContain('public.sec_user_regulators(_uid)');
    expect(scope).toContain('IF cardinality(regs) = 0 THEN RETURN false; END IF;');
    expect(scope).toContain('RETURN _regulator_id IS NULL OR _regulator_id = ANY (regs);');
    expect(scope).not.toMatch(/IF NOT applicable THEN RETURN true/);
  });
  it('Super Administrator stays global and portfolio holders keep the portfolio rule', () => {
    expect(scope).toContain('IF public.is_super_admin(_uid) THEN RETURN true; END IF;');
    expect(scope).toContain('RETURN public.staff_portfolio_allows(');
  });
  it('the shared complaint guard applies the regulator limit', () => {
    expect(body(children, 'mc02_complaint_guard')).toContain(
      'NOT public.complaint_read_within_portfolio(v_uid, c.regulator_id, c.licensee_id)',
    );
  });
});

describe('complaint routines apply the scope test', () => {
  it.each([
    'complaint_blockers', 'complaint_case', 'complaint_investigation_gate', 'complaint_triage_record_evaluation',
    'complaint_intake_persist_structured', 'complaint_record_closure_review', 'complaint_rfi_approve',
    'complaint_rfi_cancel', 'complaint_rfi_close', 'complaint_rfi_reject', 'complaint_rfi_submit_for_approval',
    'complaint_rfi_update_draft', 'complaint_rfi_return_item',
  ])('%s', (fn) => {
    expect(body(children, fn)).toContain('PERFORM public.complaint_scope_require(');
  });
  it.each([
    'assign_complaint', 'close_complaint', 'detect_complaint_duplicates', 'escalate_complaint_to_enforcement',
    'execute_complaint_workflow_action', 'get_complaint_available_actions', 'get_complaint_tracking',
    'link_complaint_licensee', 'manual_escalate_complaint', 'resolve_complaint', 'resolve_complaint_entity_context',
    'retry_complaint_triage', 'start_complaint_investigation', 'transition_complaint_status',
    'update_complaint_severity', 'confirm_complaint_duplicate',
  ])('%s', (fn) => {
    expect(body(actions, fn)).toContain('PERFORM public.complaint_scope_require(');
  });
  it('lists, counts and analytics are limited by regulator scope', () => {
    const limit = 'public.complaint_read_within_portfolio(v_uid, c.regulator_id, c.licensee_id)';
    expect(body(actions, 'list_complaints')).toContain(limit);
    for (const fn of ['complaints_analytics', 'complaints_dashboard_counts', 'complaint_intake_queue', 'complaint_intake_queue_counts']) {
      expect(body(children, fn)).toContain(limit);
    }
  });
});
