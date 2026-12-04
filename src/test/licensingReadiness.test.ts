import { describe, expect, it } from 'vitest';
import {
  blockingReadinessGates,
  groupMissingItemsBySection,
  readinessGateReason,
  requirementFormLink,
  requirementPresentation,
} from '@/lib/licensingReadiness';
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

  it('counts outstanding forms without claiming why they are outstanding', () => {
    const text = readinessGateReason({ gate: 'forms_documents', state: 'REQUIRED_AND_INCOMPLETE', required_count: 2, outstanding_count: 1 });
    expect(text).toBe('1 of 2 required form(s) outstanding');
    expect(text).not.toContain('not yet submitted');
  });
});

// Shape returned by the server for APP-2026-002022 on 4 Dec 2026 (read-only read-back).
const linkageRequirement = {
  requirement_id: '08ff0c8e-da54-4b70-a50b-e7ee3b892921',
  template_id: 't-credit-union',
  form_name: 'Credit Union Pre-License Application FormM',
  is_required: true,
  requirement_status: 'PENDING',
  outstanding: true,
  blocking: true,
  diagnosis: 'SUBMITTED_NOT_LINKED',
  reason: 'A submitted response exists for this form, but the requirement is not linked to it. The form is not incomplete. The link is made automatically when the application is submitted or final approval is attempted.',
  field_evaluation: 'EVALUATED',
  missing_items: [],
  not_evaluated: [],
};

describe('form requirement diagnosis shown on both screens', () => {
  it('tells a linkage problem apart from an incomplete or unsubmitted form', () => {
    expect(requirementPresentation(linkageRequirement)).toEqual({ label: 'Submitted, link not recorded', tone: 'attention' });
    expect(requirementPresentation({ diagnosis: 'DRAFT_INCOMPLETE' })).toEqual({ label: 'Incomplete', tone: 'incomplete' });
    expect(requirementPresentation({ diagnosis: 'DRAFT_NOT_SUBMITTED' })).toEqual({ label: 'Not submitted', tone: 'incomplete' });
    expect(requirementPresentation({ diagnosis: 'NOT_STARTED' })).toEqual({ label: 'Not started', tone: 'incomplete' });
    expect(requirementPresentation({ diagnosis: 'CONFIGURATION_MISSING' })).toEqual({ label: 'Configuration missing', tone: 'attention' });
    expect(requirementPresentation({ diagnosis: 'VERSION_MISMATCH' }).label).toBe('Form version mismatch');
  });

  it('shows cleared and waived forms as settled', () => {
    expect(requirementPresentation({ diagnosis: 'CLEAR' }).tone).toBe('clear');
    expect(requirementPresentation({ diagnosis: 'WAIVED' }).tone).toBe('neutral');
  });

  it('never presents an unknown server diagnosis as clear', () => {
    expect(requirementPresentation({ diagnosis: 'SOMETHING_NEW' }).tone).toBe('attention');
  });

  it('groups missing items under their section in server order', () => {
    const groups = groupMissingItemsBySection([
      { section_id: 's1', section_title: 'KYC Procedures', label: 'Record Retention Policy', kind: 'field' },
      { section_id: 's2', section_title: 'Correspondent Relationships', label: 'Principal Relationships', kind: 'field' },
      { section_id: 's1', section_title: 'KYC Procedures', label: 'KYC Procedures Document', kind: 'document' },
    ]);
    expect(groups.map((g) => [g.sectionTitle, g.items.map((i) => i.label)])).toEqual([
      ['KYC Procedures', ['Record Retention Policy', 'KYC Procedures Document']],
      ['Correspondent Relationships', ['Principal Relationships']],
    ]);
    expect(groupMissingItemsBySection(undefined)).toEqual([]);
  });

  it('links to the affected form and section', () => {
    expect(requirementFormLink('app-1', 'tpl-9', 'sec-3')).toBe('/applications/app-1?tab=form&form=tpl-9&section=sec-3');
    expect(requirementFormLink('app-1', 'tpl-9')).toBe('/applications/app-1?tab=form&form=tpl-9');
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
