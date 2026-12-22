import { describe, expect, it } from 'vitest';
import { toTimelineEvent } from '@/hooks/useComplaintInvestigation';

describe('investigation activity rows', () => {
  it('turns a server row with a record detail into displayable text', () => {
    const e = toTimelineEvent({
      occurred_at: '2026-12-22T12:33:00Z', event_type: 'complaint.workflow.instance_opened', source: 'WORKFLOW',
      detail: { step: 'mc_investigation_setup', event: 'complaint.triage.confirmed', instance_id: 'x', workflow_id: 'y' },
    });
    expect(e).toEqual({ at: '2026-12-22T12:33:00Z', source: 'workflow', label: 'Workflow instance opened', detail: null });
  });
  it('shows the rationale or subject and never an id', () => {
    expect(toTimelineEvent({ occurred_at: 't', event_type: 'allegation.created', source: 'ALLEGATION', detail: { allegation_id: 'abc', rationale: 'Fee not in the agreement' } }).detail)
      .toBe('Fee not in the agreement');
    expect(toTimelineEvent({ occurred_at: 't', event_type: 'correspondence.outbound', source: 'CORRESPONDENCE', detail: { subject: 'Request for statements' } }).detail)
      .toBe('Request for statements');
  });
});
