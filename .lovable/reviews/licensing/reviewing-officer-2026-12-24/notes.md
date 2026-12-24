# Reviewing-officer assignment

Rule: authorised staff can assign/reassign the handling officer without editing company identity, answers or approval steps. The Primary User cannot assign regulator staff. Assignment is distinct from applicant editing.

Checked paths:
- Application detail and shared case header: read. Previously display-only; now provides permission-gated officer assignment for internal audience through application_triage_update.
- Application queue bulk triage: read. Uses the same command; management control now follows its edit permission and invalidates detail. Shared result helper refuses success when the selected count was not updated.
- Application read model and command: live definitions read. Case owner is applications.assigned_to. The command derives auth.uid, requires application_management.edit, has no draft/submitted restriction, and changes assignment/priority metadata only. No schema or permission changes made.
- Assignment audit: live trigger log_application_triage_change read; records old/new assignment and auth.uid.
- My Work / AssignWorkDialog / supervisory_work_item_assign / apply / view: read. Distinct task-owner overlay, not application assignment; unchanged.
- Periodic returns FilingDetail / useAssignFiling: read. Uses its own returns_assign_filing command, permission and cache; unchanged. This request concerns post-licence applications.

Verification:
- 29 focused tests pass (officer assignment, triage result, licensing guardrails, permission authorisation).
- Draft/in_progress/submitted/under_review assignment interactions exercised with mocked command; exact payload, result/refusal and invalidation asserted.
- Primary User live browser shows no assignment action before/after reload. Empty-ID-list authorization probe refused with Application management authority required; cannot mutate any record.
- Latest build after changes: build OK.

Limits:
- Live staff save/reassignment and persisted owner were not exercised. Specific-account sign-in refused; user skipped switching preview to Super Admin. No existing record was reassigned, submitted or otherwise changed.
- Existing command scope/assignee validation is unchanged; frontend is not a security boundary.
