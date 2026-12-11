import { describe, it, expect } from 'vitest';
import {
  formCheckProblems, deactivateReasonProblem, formCheckRuleText, checksForRegulator,
  numericFields, type FormCheckInput, type FormCheckField,
} from './returnFormCheck';

const fields: FormCheckField[] = [
  { field_name: 'total_assets', field_type: 'number', label: 'Total assets' },
  { field_name: 'total_liabilities', field_type: 'decimal', label: 'Total liabilities' },
  { field_name: 'total_capital', field_type: 'calculated', label: 'Total capital' },
  { field_name: 'auditor_name', field_type: 'text', label: 'Auditor name' },
];

const good: FormCheckInput = {
  form_template_id: 'form-1', rule_code: 'BALANCE_SHEET', label: 'Balance sheet must balance',
  message_template: 'Total assets {lhs} differs from {rhs} by {diff}.',
  lhs_field: 'total_assets', rhs_fields: ['total_liabilities', 'total_capital'],
  tolerance: '0.01', severity: 'ERROR',
};

describe('form check input rule', () => {
  it('accepts number fields from the published version', () => {
    expect(formCheckProblems(good, { isNew: true, fields, hasPublishedVersion: true })).toEqual({});
  });

  it('names a field that is not on the published version', () => {
    const p = formCheckProblems({ ...good, lhs_field: 'gone_field' }, { isNew: true, fields });
    expect(p.lhs_field).toBe("Field 'gone_field' is not on the published version of this form");
  });

  it('names a field that is not a number field', () => {
    const p = formCheckProblems({ ...good, rhs_fields: ['total_liabilities', 'auditor_name'] }, { isNew: true, fields });
    expect(p.rhs_fields).toBe("Field 'auditor_name' is not a number field");
  });

  it('refuses a form with no published version', () => {
    const p = formCheckProblems(good, { isNew: true, fields: [], hasPublishedVersion: false });
    expect(p.form_template_id).toBe('This form has no published version');
  });

  it('refuses the total field among the fields added up, and repeats', () => {
    expect(formCheckProblems({ ...good, rhs_fields: ['total_assets'] }, { isNew: true, fields }).rhs_fields)
      .toContain('cannot also be one of the fields added up');
    expect(formCheckProblems({ ...good, rhs_fields: ['total_capital', 'total_capital'] }, { isNew: true, fields }).rhs_fields)
      .toBe('A field can be added up only once');
    expect(formCheckProblems({ ...good, rhs_fields: [] }, { isNew: true, fields }).rhs_fields)
      .toBe('At least one field to add up is required');
  });

  it('refuses a negative tolerance and a malformed code', () => {
    expect(formCheckProblems({ ...good, tolerance: '-1' }, { isNew: true, fields }).tolerance).toBeTruthy();
    expect(formCheckProblems({ ...good, rule_code: '1bad code' }, { isNew: true, fields }).rule_code).toBeTruthy();
    expect(formCheckProblems({ ...good, rule_code: '1bad code' }, { isNew: false, fields }).rule_code).toBeUndefined();
  });

  it('offers only number fields', () => {
    expect(numericFields(fields).map((f) => f.field_name)).toEqual(['total_assets', 'total_liabilities', 'total_capital']);
  });
});

describe('deactivation reason rule', () => {
  it('needs at least 10 characters after trimming', () => {
    expect(deactivateReasonProblem('')).toBeTruthy();
    expect(deactivateReasonProblem('          ')).toBeTruthy();
    expect(deactivateReasonProblem('  too short ')).toBeTruthy(); // 9 characters
    expect(deactivateReasonProblem('superseded')).toBeNull(); // 10 characters
  });
});

describe('form check list', () => {
  it('describes the rule with field labels', () => {
    expect(formCheckRuleText('total_assets', ['total_liabilities', 'x_unknown'], fields))
      .toBe('Total assets = Total liabilities + x_unknown');
  });

  it('follows the working regulator and shows nothing without one', () => {
    const checks = [{ id: 'a', regulator_id: 'r1' }, { id: 'b', regulator_id: 'r2' }, { id: 'c', regulator_id: null }];
    expect(checksForRegulator(checks, 'r1').map((c) => c.id)).toEqual(['a']);
    expect(checksForRegulator(checks, null)).toEqual([]);
  });
});
