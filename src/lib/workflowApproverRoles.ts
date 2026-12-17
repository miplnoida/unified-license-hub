/**
 * Approval-workflow levels can only be assigned to roles the workflow engine
 * recognises (the roles mirrored in the legacy `roles` table). The server
 * silently drops any other role from a level, so the editor refuses it up
 * front with an explanation instead of letting the tick vanish.
 */
export interface WorkflowApproverRoleLike {
  name: string;
  workflow_assignable?: boolean;
}

export function roleUsableAsWorkflowApprover(role: WorkflowApproverRoleLike | null | undefined): boolean {
  return !!role && role.workflow_assignable !== false;
}

export function workflowApproverRefusal(role: WorkflowApproverRoleLike): string {
  return `${role.name} cannot be used as a workflow approver yet. Approval workflows currently recognise only the original roles; choose one of those or use Specific Users.`;
}
