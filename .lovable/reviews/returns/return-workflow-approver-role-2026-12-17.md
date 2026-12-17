# Approval Workflows — "Returns Supervisor" cannot be ticked on Return Workflow Level 1 (2026-12-17)

## Cause (read-only)
- The role tick boxes list the current role catalogue (`sec_roles`, 70 roles).
- The level-save guard `trg_validate_approval_step_role` keeps only roles present in the original `roles` table (26). 45 roles, Returns Supervisor included, are removed from `approver_config.role_ids` and the save still answers 200 — the tick vanished without a message (seen in the owner's Preview session at 11:30 UTC).
- Sign-off at run time (`user_can_act_on_workflow_step`) also matches only original-table role holdings (`user_dynamic_roles`), so loosening the guard alone would not let a Returns Supervisor act.

## Change made (screen only)
- Roles the workflow engine cannot use are shown muted; ticking one explains why and sends no save (`src/lib/workflowApproverRoles.ts`, `ApproverConfigEditor.tsx`, `useRoles.ts`; test `src/test/workflowApproverRoles.test.ts`).
- Browser: certification System Administrator, Return Workflow → Edit Steps → tick Returns Supervisor → message shown, box stays clear, no save request.

## Where the Return Workflow is used
- Type `return`, Saint Lucia FSRA, Level 1 and Level 2 both Super Admin. It is resolved only by `resolve_return_workflow` for the original returns records (`returns_filed`: 0 rows). The original return review page is no longer reachable from any route.
- Current return filings (`return_filings`) do not read Approval Workflows; they follow the fixed review steps in Returns Queue.

## Seen, not changed
- The certification Workflow Administrator cannot read the role catalogue, so Level 1 shows "Selected role no longer exists" for that role.
- Owner decisions pending: let approval workflows recognise the current role catalogue (backend); whether return filings should follow the configurable Return Workflow.
