import { describe, expect, it } from 'vitest';
import { blockingReadinessGates, readinessGateReason } from '@/lib/licensingReadiness';
import { describeWorkflowActionFailure } from '@/hooks/useWorkflowEngine';
import { isApplicantEditable } from '@/lib/applicationStatus';

// Shape recorded by the server for APP-2026-002022 on 3 Dec 2026.
const refusal = {
  error: 'Licensing prerequisites are not satisfied for this application',
  code: 'BUSINESS_CONFIGURATION_REQUIRED',
  readiness: {
    state: 'BUSINESS_CONFIGURATION_REQUIRED',
    gates: [
      { gate: 'registration_handoff', state: 'PASS' },
      { gate: 'workflow', state: 'PASS' },
      { gate: 'forms_documents', state: 'BUSINESS_CONFIGURATION_REQUIRED', reason: 'No form/document requirements are bound to this application', required_count: 0 },
      { gate: 'fees', state: 'PASS' },
      { gate: 'fit_and_proper', state: 'NOT_APPLICABLE' },
      { gate: 'conditions', state: 'NOT_APPLICABLE' },
      { gate: 'coordination', state: 'PASS' },
    ],
  },
};

describe('licensing readiness shown to the approver', () => {
  it('names only the failing prerequisite', () => {
    const blocking = blockingReadinessGates(refusal.readiness);
    expect(blocking.map((g) => g.gate)).toEqual(['forms_documents']);
  });

  it('puts the failing prerequisite and its reason in the refusal message', () => {
    const message = describeWorkflowActionFailure(refusal);
    expect(message).toContain('forms documents');
    expect(message).toContain('No form/document requirements are bound to this application');
  });

  it('explains outstanding required forms', () => {
    expect(
      readinessGateReason({ gate: 'forms_documents', state: 'REQUIRED_AND_INCOMPLETE', required_count: 2, outstanding_count: 1 }),
    ).toBe('1 of 2 required form(s) not yet submitted');
  });
});

describe('applicant editability mirrors the server rule', () => {
  const submitted = '2026-12-03T12:38:48Z';

  it('is editable before payment and first submission', () => {
    expect(isApplicantEditable({ status: 'draft', submitted_at: null })).toBe(true);
    expect(isApplicantEditable({ status: 'in_progress', submitted_at: null })).toBe(true);
  });

  it('is locked after submission, at any review step', () => {
    expect(isApplicantEditable({ status: 'submitted', submitted_at: submitted })).toBe(false);
    expect(isApplicantEditable({ status: 'in_progress', submitted_at: submitted })).toBe(false);
    expect(isApplicantEditable({ status: 'approved', submitted_at: submitted })).toBe(false);
  });

  it('reopens only while a correction is outstanding', () => {
    for (const status of ['info_requested', 'query_raised', 'returned_for_correction', 'resubmission_requested', 'resubmission_required']) {
      expect(isApplicantEditable({ status, submitted_at: submitted })).toBe(true);
    }
  });
});
