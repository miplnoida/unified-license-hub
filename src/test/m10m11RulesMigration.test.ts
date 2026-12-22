/**
 * Modules 10-11 (prudential and AML/CFT supervision) — rule contract tests.
 *
 * Static assertions over the structure changes recorded for these modules, so a
 * later edit cannot silently drop a rule the certification run relied on. The
 * behaviour itself is exercised by scripts/verify-m10-m11-rules.sql and by the
 * browser journeys recorded in the certification workbook.
 */
import { describe, it, expect } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { AML_PORTFOLIO_VIEW_MODULES } from '@/routes/AmlPortfolioRoute';
import {
  FACT_DATA_TYPE_OPTIONS, FACT_DIRECTION_OPTIONS, FACT_MISSING_OPTIONS,
  MATERIALITY_ADJUSTMENT_OPTIONS, MATERIALITY_COMPARATOR_OPTIONS,
} from '@/hooks/useAmlCalculationPolicy';

const dir = resolve(__dirname, '../../drizzle/migrations');
const files = readdirSync(dir).filter((f) => f.endsWith('.sql'));
const sql = (name: string) => {
  const f = files.find((x) => x.includes(name));
  if (!f) throw new Error(`migration not found: ${name}`);
  return readFileSync(resolve(dir, f), 'utf-8');
};

describe('prudential thresholds and rating components', () => {
  it('refuses contradictory, incomplete and duplicate thresholds', () => {
    const s = sql('prudential_threshold_save_defaults_start_date');
    expect(s).toContain('THRESHOLD_DUPLICATE');
    expect(s).toContain('a "between" rule needs an upper value');
    expect(s).toContain('for an "at least" rule the warning value cannot be below the breach value');
  });
  it('limits a rating component weight to above 0 and at most 100, and refuses duplicates', () => {
    const s = sql('prudential_rating_components_governed_save_and_score');
    expect(s).toContain('the weight must be above 0 and no more than 100');
    expect(s).toContain('COMPONENT_DUPLICATE');
  });
});

describe('prudential assessment, breach and group rules', () => {
  it('refuses an incomplete assessment for review', () => {
    const s = sql('prudential_assessment_submit_requires_complete');
    expect(s).toContain('ASSESSMENT_INCOMPLETE: record a rating for every component before submitting');
    expect(s).toContain('FILING_NOT_OWNED');
  });
  it('escalates a breach once only and only for its own institution', () => {
    const s = sql('prudential_breach_escalation_link_atomic');
    expect(s).toContain('BREACH_ALREADY_ESCALATED');
    expect(s).toContain('the enforcement case does not belong to the institution of this breach');
  });
  it('keeps financial group changes inside the supervisory scope', () => {
    expect(sql('financial_group_changes_follow_group_scope')).toContain('GROUP_OUT_OF_SCOPE');
  });
});

describe('AML/CFT assessment rules', () => {
  it('counts evidence attached before a question is answered', () => {
    expect(sql('question_evidence_count_before_answer')).toContain('jsonb_array_len_safe(r.evidence_refs)');
  });
  it('matches scored questions by identity, not by code', () => {
    const s = sql('calc_question_matched_by_identity');
    expect(s).toContain('mq.id = r.methodology_question_id');
    expect(s).not.toMatch(/mq\.question_code = r\.question_code/);
  });
  it('resolves an attached document to assessment evidence and still refuses evidence outside the context', () => {
    const s = sql('outcome_evidence_resolve_document');
    expect(s).toContain('b.source_object_id = i');
    expect(s).toContain('evidence_not_in_context');
    expect(s).toContain('evidence_required');
  });
  it('refuses a past review date and a past corrective-action target date', () => {
    const s = sql('review_and_target_dates_not_in_past');
    expect(s).toMatch(/_revised < current_date[\s\S]*revised_due_date_in_past/);
    expect(s).toMatch(/_target_date < current_date[\s\S]*target_date_in_past/);
  });
});

describe('AML/CFT portfolio page access', () => {
  it('uses the same two viewing rights the server report and export accept', () => {
    expect([...AML_PORTFOLIO_VIEW_MODULES].sort()).toEqual(['aml_supervision', 'supervisory_spine']);
    const fns = files.map((f) => readFileSync(resolve(dir, f), 'utf-8'))
      .filter((s) => /FUNCTION public\.supervisory_portfolio_report\(/.test(s));
    if (fns.length) {
      expect(fns[fns.length - 1]).toMatch(/ARRAY\['aml_supervision\.view','supervisory_spine\.view'\]/);
    }
  });
});

describe('AML/CFT methodology version, policy basis and scoring set-up', () => {
  it('refuses activation without a current approval by someone other than the author and submitter', () => {
    const s = sql('methodology_activation_requires_independent_approval');
    expect(s).toContain('activation_refused: independent_approval_required');
    expect(s).toMatch(/a\.decided_by IS DISTINCT FROM _row\.created_by[\s\S]*a\.decided_by IS DISTINCT FROM _row\.reviewed_by/);
    expect(s).toContain("'allowed', _m.status = 'APPROVED' AND _m.origin <> 'MIPL_REFERENCE' AND _can_manage_regulator AND _independent_approval");
    expect(s).not.toContain('Operational activation is not included in this review wave.');
  });
  it('refuses an assessment when the approved package names another methodology or scoring set-up', () => {
    const s = sql('assessment_policy_basis_matches_methodology');
    expect(s).toContain('POLICY_BASIS_METHODOLOGY_MISMATCH');
    expect(s).toContain('POLICY_BASIS_CALCULATION_MISMATCH');
  });
  it('carries a scoring set-up forward only from an active or approved previous version', () => {
    const s = sql('calculation_setup_carried_to_new_methodology_version');
    expect(s).toContain('no_previous_version');
    expect(s).toContain('already_configured');
    expect(s).toMatch(/c\.status IN \('ACTIVE','APPROVED'\)/);
  });
  it('offers only the scoring choices the server accepts', () => {
    expect([...MATERIALITY_COMPARATOR_OPTIONS].sort()).toEqual(['GT', 'GTE', 'LT', 'LTE']);
    expect([...MATERIALITY_ADJUSTMENT_OPTIONS].sort()).toEqual(['FACTOR_MATERIALITY', 'FLOOR_AT_BAND', 'NO_ADJUSTMENT']);
    expect([...FACT_DIRECTION_OPTIONS].sort()).toEqual(['HIGHER_IS_HIGHER_RISK', 'LOWER_IS_HIGHER_RISK']);
    expect([...FACT_MISSING_OPTIONS].sort()).toEqual(['EXCLUDE', 'NOT_CALCULABLE', 'TREAT_AS_HIGHEST_RISK']);
    expect([...FACT_DATA_TYPE_OPTIONS].sort()).toEqual(['AMOUNT', 'BOOLEAN', 'COUNT', 'NUMERIC', 'PERCENTAGE', 'RATIO']);
  });
});

describe('AML/CFT final closure: applicability, fact provenance, review submission, action access', () => {
  it('derives Not Applicable for questions of a risk factor the pinned scoring set-up leaves out', () => {
    const s = sql('excluded_factor_questions_not_applicable');
    expect(s).toMatch(/IN \('EXCLUDED_NOT_MATERIAL','NOT_APPLICABLE'\)/);
    // derived from the factor evaluation of the assessment, never stored and never deleting answers
    expect(s).toContain('supervisory_assessment_factor_evaluation_internal(_assessment_id)');
    expect(s).toContain("THEN 'NOT_APPLICABLE' ELSE COALESCE(o.to_state, p.plan_state) END");
    expect(s).not.toMatch(/DELETE FROM public\.supervisory_assessment_question_response/);
    // mandatory-question and required-fact gaps skip the excluded factor
    expect(s.match(/AND NOT public\.supervisory_assessment_factor_excluded_internal\(_assessment_id, d{1,2}\.dimension_code\)/g)?.length).toBe(2);
    expect(s).toContain("'RISK_FACTOR_EXCLUDED'");
  });
  it('requires reference, version and same-assessment evidence for a sourced fact, and a permitted, reasoned manual entry', () => {
    const s = sql('aml_fact_provenance_required');
    for (const code of ['source_reference_required', 'source_reference_invalid', 'source_version_required',
      'evidence_required', 'evidence_invalid', 'evidence_not_permitted', 'manual_entry_not_permitted', 'manual_reason_required']) {
      expect(s).toContain(code);
    }
    expect(s).toContain('_ev.entity_id IS DISTINCT FROM _a.entity_id');
    expect(s).toContain('_ev.assessment_id <> _assessment_id');
    // incomplete provenance blocks submission of an AML/CFT assessment
    expect(s).toContain("'blocking', (_dq > 0 AND _a.domain_code = 'AML_CFT')");
  });
  it('routes every AML/CFT submission through the governed review submission', () => {
    const s = sql('aml_submit_always_opens_review_round');
    expect(s).toMatch(/IF _a\.domain_code = 'AML_CFT' AND _to_status = 'submitted' THEN\s+RETURN public\.supervisory_assessment_submit_for_review\(_assessment_id, _rationale\);/);
    // approval through the older route stays refused
    expect(s).toContain('governed_approval_required');
  });
  it('keeps the full action record staff-only and lets an institution respond only to actions in its list', () => {
    const a = sql('institution_action_access_scoped_only');
    expect(a).toContain('prudential_action_visible_to_institution_user');
    expect(a).toContain('prudential_action_staff_can_read');
    const r = sql('institution_response_only_on_listed_actions');
    expect(r).toContain('prudential_action_visible_to_institution_user');
  });
  it('carries facts and fact score bands into a new version', () => {
    expect(sql('methodology_new_version_carries_facts')).toContain('supervisory_methodology_fact_requirement');
    expect(sql('scoring_copy_carries_fact_bands')).toMatch(/band/i);
  });
});
