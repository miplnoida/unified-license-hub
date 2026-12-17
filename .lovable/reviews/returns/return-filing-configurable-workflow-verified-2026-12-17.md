# Configurable Return Workflow — browser verification (2026-12-17)

## Scope and safeguards

- Owner selected **Use Return Workflow** for canonical return filings. The separate decision to keep approver eligibility limited to original roles or Specific Users is unchanged.
- Applied migrations `0122_return_filing_configurable_workflow` and `0123_return_filing_workflow_super_admin_override`.
- No existing filing was backfilled or given a workflow instance. The pre-change Real Estate filing `FIL-2026-000001-1579` remains ACCEPTED at its original `2026-12-17 11:15:15.690785+00` timestamp.
- All positive filing and review actions used the normal browser UI with synthetic certification accounts. No direct API call created or decided a filing. No temporary membership or role grant was added.
- No publication, payment, scheduler activation, AML/FSRA/STR change, or existing-business-record decision was performed.

## Implemented rules

- A new submission resolves the most specific active published `entity_type='return'` workflow by filing regulator and obligation taxonomy, then pins its version snapshot.
- Current-level approver authority comes from the pinned snapshot, not later live step edits. Existing Returns permission and institution-scope checks still apply.
- Non-final approval advances one level. Only final-level approval can set filing/version ACCEPTED and complete the instance.
- Rejection, correction, send-back and escalation require the corresponding action in the pinned level configuration. Required comments and the existing maker–checker separation are enforced server-side.
- Blocking validation findings or an open request prevent approval/escalation.
- Correction pauses the instance and creates a new draft. Resubmission restarts that same pinned instance at Level 1; later configuration changes do not alter it.
- Filings already in flight without a `return_filing` instance retain the previous fixed review controls.

## Browser evidence

### Annual return — two levels

- Created and submitted `FIL-2026-000009-fe4a` / filing `beac3e02-2b30-4247-8e01-f897b4feea34` for synthetic Meridian Commercial Bank Limited through New Return.
- Institution completed both pinned forms, accepted the declaration, and submitted. Filing entered UNDER_REVIEW at Level 1 and became read-only.
- Certification Returns Supervisor, which is not in the pinned original approver role, saw Level 1 but no approval or direct-accept action.
- Certification System Administrator approved Level 1 with a written rationale. Filing remained UNDER_REVIEW, open, and moved to Level 2.
- Level 2 approval accepted and closed the filing.
- Read-back: instance `be82b49a-8bd5-4bac-b0b3-f2a5e0f64c7c`, pinned workflow version `c4c354d8-366c-4f02-8448-e0f0f59ff87a`, status completed, exactly two approval actions (Level 1 and Level 2).
- Screenshots: `return-workflow-level-two-pending-2026-12-17.png`, `return-workflow-final-accepted-2026-12-17.png`.

### Quarterly return — correction, restart, send-back

- Created and submitted `FIL-2026-000010-3c39` / filing `48fe9b5d-6a48-4cb8-8934-07b4566d83a6` through the normal institution journey.
- Level 1 Request correction created draft v2 and paused the workflow.
- Institution completed and submitted v2 through the normal forms. The same instance `77fb5615-fa22-4e75-8b75-d992c2086530` restarted at Level 1 with the same pinned workflow version.
- Level 1 approval advanced to Level 2; Send back returned it to Level 1 without closing it; Level 1 was approved again; Level 2 final approval accepted it.
- Read-back: two filing versions, one workflow instance, five distinct workflow actions in order: request_resubmission, approve, send_back, approve, approve. Filing and instance are ACCEPTED/completed.
- Screenshots: `return-workflow-correction-2026-12-17.png`, `return-workflow-corrected-accepted-2026-12-17.png`.

### Legacy compatibility

- Read-only browser check of pre-change submitted filing `28d0b636-7249-459f-a7a2-c142e9fba78e` showed its previous Start regulatory review / Accept filing controls and no workflow card. No decision was made.
- Final filing total is 100: 98 pre-existing plus the two synthetic filings above.

## Regression and build

- `bunx vitest run src/test/returnFilingConfigurableWorkflow.test.ts src/test/returnsCanonicalTruth.test.ts src/test/workflowApproverRoles.test.ts src/test/workflowVersioningMigration.test.ts`
- Result: **4 files, 39 tests passed**.
- Preview build log: **build OK** after the latest source change.

## Notification issue requiring owner review

The certification accounts used were not marked in the durable QA-origin registry (`qa_origin_state=genuine`, reason `classified_no_test_marker`). Normal return notifications therefore dispatched email rather than being suppressed.

- `notification_dispatch_log` records **40 email rows with status `sent`** across **8 distinct recipient addresses** between `2026-12-17 11:50:11.271+00` and `11:54:43.496+00`.
- 10 rows went to three known certification addresses; 30 rows went to five other configured staff recipients.
- `sent` is the recorded handoff status, not proof of inbox delivery. No inbox check was performed and no delivery log was altered.
- Further workflow test actions were stopped after this was discovered. No scheduler or email service was activated manually.

## Rollback and pending decision

- Exact pre-change function definitions and a safety guard are preserved in `rollback-return-filing-configurable-workflow-2026-12-17.sql`. The rollback intentionally refuses while canonical workflow instances exist rather than stranding in-flight levels.
- Apex has no active published Return Workflow. Future Apex submissions will receive `RETURN_WORKFLOW_NOT_CONFIGURED` until the owner chooses and configures its Level 1 and final approvers. The question is open; no Apex workflow was created or assigned automatically.
