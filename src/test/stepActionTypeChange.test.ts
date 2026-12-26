import { describe, expect, it, vi } from 'vitest';
vi.mock('@/integrations/supabase/client', () => ({ supabase: {} }));
import { withActionType } from '@/components/workflows/StepActionsEditor';

const rejected = { action_type: 'reject' as const, next_step_mode: 'end_workflow' as const, next_step_id: null, end_state: 'rejected' as const };

describe('changing a step action type sets the outcome that action means', () => {
  it.each(['return_for_correction', 'request_more_info', 'request_resubmission'] as const)('%s returns to the applicant, never rejects or moves on', (type) => {
    expect(withActionType(rejected, type)).toEqual({ action_type: type, next_step_mode: 'return_to_applicant', next_step_id: null, end_state: null });
  });
  it('send back goes to the previous step, approve moves on, reject ends as rejected', () => {
    expect(withActionType(rejected, 'send_back').next_step_mode).toBe('previous');
    expect(withActionType(rejected, 'approve')).toMatchObject({ next_step_mode: 'next', end_state: null });
    expect(withActionType({ ...rejected, action_type: 'approve', next_step_mode: 'next', end_state: null }, 'reject')).toMatchObject({ next_step_mode: 'end_workflow', end_state: 'rejected' });
  });
});
