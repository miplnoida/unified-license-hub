# Real Estate licence approval workflow — 2026-12-17

Owner request: "create a approval workflow and assign it" for APP-2026-002050, after direct Approve was refused (final approval runs only through a workflow).

## Change (exact SQL saved alongside)
- `real-estate-workflow-2026-12-17-create.sql`: workflow `ca9bbe0a-6d29-40b4-891b-861a214070c2` "Real Estate Licence Approval Workflow", pre-licence application type, regulator Apex Commercial Bank Regulatory Authority (the application's regulator; chosen from the record, not assigned to the sector), sector Real Estate; published version 1 `4b94bb71-9d12-4fdc-8fd6-199b7d63780d`.
  - Step 1 Licensing Officer Review `0c82cbe9-87c8-42ef-a5b9-f71e1e603745` (Licensing Officer): Approve → next, Return for correction.
  - Step 2 Final Approval `38e0074e-017d-4fbc-8337-4488bddae885` (Approver/Decision-Maker): Approve → approved, Reject, Send back, Return for correction.
  - Inserted in one statement with the published version set at creation, so no `workflow.published` notice was queued (read-back: 0).
- `real-estate-workflow-2026-12-17-attach.sql`: active workflow instance `17fe9522-9589-4ddd-a9d5-b337b4deb855` for APP-2026-002050 at step 1; application `workflow_id`/`current_step_id` set in the trusted workflow context (same writes as `repair_application_workflow`, which the data tool may not execute).

## Read-back
- Workflow active, version "published v1", steps/actions as above, role lists normalised by the step trigger.
- APP-2026-002050: status `submitted`, `submitted_at` 2026-12-17 05:30:43.834622+00 unchanged, regulator unchanged, instance active, version pinned with snapshot, SLA on_track; 0 notification events queued for the application.

## Not verified
- No signed-in browser check of the Review tab or of either Approve action.
- Licence readiness at final approval (Fit & Proper, decision gates, licence term settings for Real Estate) was not evaluated: the read tool may not run those server checks.

Rollback saved as `rollback-real-estate-workflow-2026-12-17.sql`; not executed. No email, payment, permission, publish or scheduler change.
