import { describe, expect, it } from 'vitest';
import { roleUsableAsWorkflowApprover, workflowApproverRefusal } from '@/lib/workflowApproverRoles';

describe('workflow approver roles', () => {
  it('accepts a role the workflow engine recognises', () => {
    expect(roleUsableAsWorkflowApprover({ name: 'Super Admin', workflow_assignable: true })).toBe(true);
    expect(roleUsableAsWorkflowApprover({ name: 'Licensing Officer' })).toBe(true);
  });
  it('refuses a role the workflow engine would silently drop, with a reason', () => {
    const role = { name: 'Returns Supervisor', workflow_assignable: false };
    expect(roleUsableAsWorkflowApprover(role)).toBe(false);
    expect(workflowApproverRefusal(role)).toContain('Returns Supervisor cannot be used as a workflow approver yet');
  });
  it('refuses a missing role', () => {
    expect(roleUsableAsWorkflowApprover(undefined)).toBe(false);
  });
});
