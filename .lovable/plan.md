# QA permission assignment matrix and functional execution

This contains the requested matrix and owner checklist. Nothing has been assigned or changed. On approval, the matrix is saved to the review records and execution starts with whichever QA account is available.

## Confirmed current state (read today)

| QA account | Current role | Regulator | Sign-in state |
|---|---|---|---|
| qa-e4-admin | Security Administrator | none | working |
| qa-e4-officer | Licensing Officer | none | temporary password, change required |
| qa-e4-analyst | Licensing Analyst | none | temporary password, change required |
| qa-e4-supervisor | Licensing Supervisor | none | temporary password, change required |
| qa-e4-approver | Approver/Decision-Maker (also holds the old built-in "admin" level, DEF-E4-01) | none | temporary password, change required |

- Only one isolated QA regulator exists: QA-B1 Regulator (active) with QA-B1 Sector. No "QA-B2" regulator was found; institution access is therefore limited to QA-B1 unless you name the QA-B2 record.
- Open queue: 267 cases (268 minus T19-04-A, now PASS).
- All roles below already exist. No role is created or edited, no Super Admin, System Administrator or Legacy Admin is used.

## Assignment matrix (existing roles only)

| Account | Keep | Add (temporary) | Regulator | Maker / checker duty |
|---|---|---|---|---|
| qa-e4-admin | Security Administrator | Regulatory Data Administrator, Workflow Administrator, Rule Engine Administrator, Notification Administrator, Auditor | none (global configuration) | Configuration maker |
| qa-e4-officer | Licensing Officer | Registration Officer, Returns Officer, Fit & Proper Officer, Complaints Officer, Inspector, Enforcement Officer, Correspondence Officer, QA Document Maker (temporary) | QA-B1 | Maker / case officer |
| qa-e4-analyst | Licensing Analyst | Conduct Analyst, Prudential Analyst | QA-B1 | Maker / analyst |
| qa-e4-supervisor | Licensing Supervisor | Conduct Supervisor, Prudential Supervisor, Returns Supervisor, Fit & Proper Supervisor, Inspection Supervisor, Complaints Supervisor, Enforcement Supervisor, QA Document Checker (temporary) | QA-B1 | Checker / reviewer |
| qa-e4-approver | Approver/Decision-Maker | Committee Member, Executive Management, Workflow Administrator | QA-B1 | Final decision; configuration checker; second approver where the supervisor was the maker |

Remove after certification: every role in the "Add" column, and the QA-B1 regulator on the four accounts. "Keep" roles stay as they are today.

## Permission names each added role brings (from the live catalogue)

- Regulatory Data Administrator: form_management view/create/edit; regulatory_data_model view/manage; report_management view; settings view
- Workflow Administrator: workflow_management view/create/edit/manage_config/view_all/publish; escalation_management view/configure; settings view
- Rule Engine Administrator: rule_engine view/edit/activate/deactivate/test/view_executions/view_alerts/manage_alerts/view_tasks/manage_tasks/view_versions/restore_versions/export
- Notification Administrator: notification_management view/dispatch/manage_templates/manage_events/test_send (test_send is not to be used: no real emails)
- Returns Officer: returns_management view/create/edit/review/workflow_action/respond_rfi
- Fit & Proper Officer: fit_and_proper view/execute/workflow_action/create/edit/submit/view_all_entities/upload_documents; screening, initiation, determinations, conditions, monitoring view/create
- Complaints Officer: complaint_management view/create/edit/assign/investigate/resolve/triage/assess_jurisdiction/review_vulnerability/upload_documents; correspondence dispatch
- Inspector: inspection_management view/create/edit/workflow_action; aml_supervision view/examine/finding_manage (AML use stays frozen)
- Enforcement Officer: enforcement_management view/create/edit/refer/issue_notice/impose_sanction/close/workflow_action
- Conduct Analyst: market_conduct view/edit/run_conduct_analytics; market_conduct_investigation (all five); complaint_management view/assign/investigate/triage; supervisory_spine view/create/edit/submit
- Prudential Analyst: prudential_supervision view/create/edit/review_returns/run_analytics/record_camels_assessment/initiate_supervisory_action; supervisory_spine view/create/edit/submit; returns_management view
- Conduct Supervisor: market_conduct approve/manage_monitoring_rules/initiate_investigation/initiate_thematic_review; complaint_management approve/close/escalate/decide_jurisdiction/refer/override_triage; supervisory_spine review/approve/assign/close/cancel
- Prudential Supervisor: prudential_supervision (full, incl. signoff_workpaper, manage_config); supervisory_spine review/approve/assign/close/cancel; returns_management edit/approve; inspection_management; enforcement decide
- Returns, Fit & Proper, Inspection, Complaints, Enforcement Supervisor: the review/approve side of each module
- QA Document Maker / Checker (temporary): document_management maker and checker sets
- Registration Officer, Correspondence Officer, Committee Member, Executive Management, Auditor: as catalogued; exact keys are written into the saved matrix

## Cases each account unlocks (queue IDs by module)

| Module | Cases | Accounts |
|---|---|---|
| 01 Configuration | 14 (T01-*) | admin maker, approver checker |
| 02 Identity and access | 13 (T02-*) | admin; officer as non-administrator for refusals |
| 03 Registration | 15 (T03-*) | officer, supervisor |
| 04 New licence | 12 (T04-*) | officer, supervisor, approver |
| 05 Fit & Proper | 13 (T05-*) | officer, supervisor, approver (committee) |
| 06 Licence lifecycle | 17 (T06-*) | officer, supervisor |
| 09 Returns | 20 (T09-*) | admin (setup), officer, supervisor |
| 10 Prudential | 20 (T10-*) | analyst, supervisor |
| 12 Supervisory planning | 15 (T12-*) incl. DEF-E3-81, DEF-E3-67 | analyst, supervisor |
| 13 Examination | 11 (T13-*) | officer, supervisor |
| 14 Findings and actions | 12 (T14-*) | officer, supervisor |
| 15 Complaints and enforcement | 13 (T15-*) incl. DEF-E4-24 | analyst, officer, supervisor |
| 16 Correspondence | 14 (T16-*) incl. DEF-E3-46b | officer, admin |
| 17 Documents | 13 (T17-*) | officer (maker), supervisor (checker) |
| 18 Reports | 14 (T18-*) | approver, supervisor, admin (auditor) |
| 19 Workflow and operations | 19 (T19-*) | admin, officer, supervisor |

Each case's acceptance criteria are checked against the session's real permissions before it is run or deferred.

## Cases needing separate authorisation or another identity

- 08 Fees and payments (15 cases): fee setup is held only by broad roles (System Administrator, Legacy Admin, Insurance Regulator). No narrow existing role fits; needs your decision before any fee configuration step. Simulated payment only.
- Global configuration (01, parts of 09, 16, 19): cannot be limited to QA-B1 by permission. Run only on QA-B1-named records; any step that would change a genuine record is listed for separate approval instead of executed.
- Institution-side steps (07 Licensee portal, 17 cases; applicant / Primary User / entity signatory steps in 03–09, 13, 14): need an existing institution-side QA identity. Primary User creation stays on hold, so these steps are recorded as dependencies; signed-out and pre-licensee parts run where an existing QA applicant account can sign in.
- Licence certificate download and DEF-E3-80: need a QA-B1 licence and institution; run if one exists, otherwise recorded.
- Frozen cases, AML/FSRA/STR, Primary User replacement and the pending request: unchanged.

## Owner action checklist (one pass, Super Administrator)

1. Open /admin/users. For officer, analyst, supervisor and approver: Edit profile → Regulator = QA-B1 Regulator → Save. Leave qa-e4-admin unassigned.
2. Open /admin/people-access. For each of the five accounts: open the user → Roles → tick the roles in the "Add" column → Save Roles.
3. Reset the temporary passwords of the four accounts (no email to a public mailbox is sent for QA identities) and complete the forced password change, or sign in to the preview as each account in turn when asked.
4. Tell me which account is signed in; I continue from there without another approval.
5. After certification: remove the "Add" roles and the QA-B1 regulator from the same two screens.

## Execution after approval

1. Save the matrix (with full permission keys and case IDs per account) to the review records.
2. Fix DEF-E4-28 (Applications and Payments open for a role without that module) and DEF-E4-29 (change buttons on Branding, Security Settings and Master Data for a view-only role) using the existing page and permission guards only; add small tests; no backend or configuration change.
3. With the current qa-e4-admin session: retest both fixes, then run the remaining cases this account can reach.
4. As each account becomes available: Partial cases first, then defect retests (DEF-E3-81, DEF-E3-80, DEF-E3-49, DEF-E3-46b, DEF-E3-67, DEF-E4-24, certificate download), then whole features and journeys with maker and checker on separate accounts.
5. Update workbook, tracker and evidence every 10–15 cases; run regression, typecheck and build; report actual PASS totals against the 130 target.

## Technical details

- Roles live in `sec_roles` / `sec_user_roles`; regulator responsibility is `profiles.regulator_id`. Self-granting is blocked by `trg_sec_user_roles_no_self_grant`, so qa-e4-admin cannot assign its own roles; the owner does it.
- DEF-E4-28: wrap `/applications` and `/payments` in the existing module route guard. DEF-E4-29: wrap the change controls in `PermissionGate` with the edit permission the server already enforces.
