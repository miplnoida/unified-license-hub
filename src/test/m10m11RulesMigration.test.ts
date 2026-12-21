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
