# Final function-specific responsibility and role isolation

## Scope and safeguards
Replace the administrator-only configuration plan with this consolidated correction. Preserve all completed development and evidence; rerun only checks affected by the latest reconciliation and correction. Target 30–45 minutes for focused execution, without treating the target as permission to skip a mandatory gate.

The user reports that the two regulator duties and Anisha's three International Bank Regulators responsibilities are saved and verified on main. Read them back without changing or repeating them. Remaining Saint Lucia/Apex assignments and real-account role grants stay on HOLD.

No changes to existing application data, regulatory or sector ownership, forms, fees, configured workflows, standard role definitions or AML/CFT functionality. No automatic real-employee grants, emails, acceptance, merge, publication or deployment.

## 1. Update and establish the baseline
In build mode, first update this draft from the latest main using the supported draft refresh and reconciliation process. Preserve both versions' protections and recorded migration history. Then confirm the running isolated environment matches the reconciled source.
Record the current helper definitions, caller dependencies, grants, effective role permissions, workflow eligibility rules and staff coverage. Add these execution tasks to roadmap.md when build mode permits project-file changes.

## 2. Isolate responsibilities by regulatory function
The inspected draft definitions show that sec_user_regulators aggregates portfolios across functions; Fit & Proper helpers and the complaint fallback consume that aggregate, and notification recipients accept portfolios without matching their function. Existing module_staff_regulators and staff_portfolio_allows provide function-aware mechanisms to investigate and reuse.

Correct the requested helpers and their affected callers:
- sec_user_regulators
- complaint_read_within_portfolio
- fp_staff_covers, fp_regulator_visible, fp_my_regulators
- sec_actor_covers_regulators, sec_actor_covers_entity
- notification_regulator_permission_holders

Do not globally narrow a shared helper without tracing its consumers. Separate generic identity/regulator information from authority to read or act on a module and record. Retain legitimate home-regulator access, explicitly authorised cross-functional responsibilities and existing administrator exceptions. Preserve effective dates, ended/expired restrictions, sector/institution boundaries and permission checks.

A Licensing & Authorisation responsibility must not expand complaints, Fit & Proper, returns, finance, supervision, enforcement, correspondence, documents, reports or notices. Supporting licensing reads must follow the licensing record and necessary permissions, not become unrelated module-wide access. Keep AML/CFT behaviour unchanged; if any required correction cannot preserve it, stop that part and report HOLD rather than alter AML/CFT.

## 3. Determine the supported restricted role mechanism
Inspect actual role assignments, scopes, permission grants and configured workflow step checks after refresh. The inspected role metadata and UI templates do not by themselves prove enforceable function-scoped assignments, and workflow reads can reference exact role IDs.

Prefer an existing supported, enforceable restricted-grant mechanism. If none fits, prepare new configurable packages without editing standard roles:
- Licensing Officer — Licensing Operations, for Aarti's approved officer-review work.
- Approver — Licensing Decisions, for Anisha's approved supervisory and final new Real Estate licence decisions.

Derive exact permissions from the real workflow commands and supporting reads. Produce an owner-review matrix listing every included permission, excluded standard-package permission, scope and reason, plus any privileges already held through other roles. Do not grant new roles to real employees before approval of this exact matrix.

Prove the proposed mechanism satisfies existing configured approval stages. Do not modify stages, impersonate a standard role, or bypass exact-role eligibility. If the supported restriction cannot satisfy the unchanged workflow, report the precise blocker and owner decision needed.

## 4. Focused verification in this draft
Use synthetic officer accounts equivalent to Aarti and Anisha, with no real emails or external side effects. Where example rows are needed, use the required draft example-data process. Exercise the normal browser licensing journey and retain focused server-side regression tests.

Verify:
1. Aarti can process an authorised application through Officer Review.
2. Anisha can perform permitted supervisory and final approval actions.
3. Self-approval and skipped independent stages are refused.
4. Identify any separate supervisory/final decision-maker requirement.
5. Cross-regulator and outside-sector access is refused.
6. Licensing scope and restricted grants add no unrelated module rights.
7. Legitimate existing home-regulator and cross-functional staff access remains.
8. Ended, expired and future responsibilities stay correctly restricted.
9. Documents, reports and notices follow function, permission and record scope.
10. AML/CFT behaviour is unchanged, using targeted compatibility evidence only, not a new frozen certification cycle.

## 5. Integration, migration and staff-impact gates
Reconcile latest main migrations and check the final journal. Validate the new correction against representative populated isolated data. Rehearse upgrade and rollback without modifying existing records or rewriting applied history; document any environment limitation instead of claiming an unperformed rehearsal passed. Keep test identities and example rows out of acceptance migrations.

Run affected automated and database tests, build and typecheck. Perform independent review of the changed access rules and grants; run independent checks concurrently where resources and dependencies permit. Compare preserved data, ownership, configuration and permissions before/after.

Repeat the read-only staff impact assessment against main using the corrected implementation. Show current versus proposed coverage for Anisha and Aarti, remaining approved Saint Lucia/Apex assignments, legitimate access losses, uncovered licensing tasks and missing independent approvers. Do not apply remaining live assignments during this correction.

## Final deliverable and decision
Save evidence after each work section and provide one final report: exact restricted permission proposals, focused results, migration and rollback evidence, unchanged AML/CFT evidence, staff impact, independent review findings and outstanding blockers. Defer workbook formatting and unaffected historical retesting.

SAFE TO ACCEPT requires every affected mandatory integration, migration, security and preservation gate to pass and the real staff impact results to be reviewed. Otherwise HOLD, stating each exact blocker and shortest safe resolution. Separate acceptance of verified code from approval and application of real-account grants. Never automatically accept or publish.
