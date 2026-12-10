# EV-E4-39 isolated run - Batch 0: environment and setup (9 Dec 2026)

Status of this batch: environment built; licensing journey NOT started (see "Why the journey stopped"). No case status changed.

## Environment
- Surface: draft "QA Certification EV-E4-39" (drft_01m9cyx4x0fm0tcstm2r3ck0fn), its own test database (drafts list: "its own test database; data changes stay in this draft and never reach the live app").
- Safety gate: applications 0, payments 0, profiles 1 (the invented seed account demo@example.com), no real users. Not the live database.
- Code: commit e29a44031. Newest files: supabase/migrations 20261028105240_..., drizzle/migrations 0089_paypal_checkout_versions_attempt_binding_events.sql.
- Database changes applied: 90 of 90 recorded (newest applied 2026-12-08 14:38 UTC). Objects from 0089 present.
- Setup sets loaded after the seed, in order, one transaction each: db/snapshots/01..05 (notification templates 430, form fields 8,698, master data items 20,950, approval steps 58). Snapshot 04 is supervisory configuration only; no AML/CFT case was opened or run.
- Browser: Python Playwright, headless Chromium, http://localhost:8080, 1280x1800. Passwords exist only under /tmp, never in this folder.
- No payment gateway configured, no scheduler switched on, no publish, no real email (all accounts are @qa.olras.invalid and appear in qa_identity_registry with source "profile").

## Accounts (all separate)
| Persona | Address | Role | Regulator |
|---|---|---|---|
| Setup Super Administrator | qa-iso-superadmin@qa.olras.invalid | super_admin | none |
| Applicant A | qa-iso-applicant-a@qa.olras.invalid | applicant | - |
| Applicant B | qa-iso-applicant-b@qa.olras.invalid | applicant | - |
| Reviewer | qa-iso-reviewer@qa.olras.invalid | Licensing Officer | Co-operatives Supervision Division |
| Approver | qa-iso-approver@qa.olras.invalid | Approver/Decision-Maker | Co-operatives Supervision Division |
| Finance verifier | qa-iso-finance@qa.olras.invalid | Finance Verification Officer (view + verify payments) | Co-operatives Supervision Division |

Sign-in confirmed in the browser for Super Administrator, applicant A and reviewer (no second-factor prompt).

## Direct statements (exact, no secrets)
1. Six accounts through the draft's account service: POST http://127.0.0.1:8001/auth/v1/admin/users with body {email, password (random, /tmp only), email_confirm: true, user_metadata: {full_name, role[, user_type, entity_name]}} - one call per address above.
2. setup/setup-accounts.sql - staff account type and Super Administrator level.
3. setup/setup-role-grants.sql - reviewer and approver role grants (granted by the Super Administrator id, not self-granted). Direct because of D-ISO-02.
4. setup/setup-finance.sql - "Verify payments" on the Finance role and the Finance grant. Direct because of D-ISO-02 and D-ISO-03.
5. setup/setup-corrections.sql - regulator of the new form and fee (setup slip, see file).
6. Browser preference only (no data): localStorage active-regulator-id set to the new regulator for the Super Administrator session, because no screen offers that choice (D-ISO-01).

## Done through the normal admin screens (Super Administrator, browser)
| Step | Screen | Result | Persisted after reload | Screenshot |
|---|---|---|---|---|
| Regulator "Co-operatives Supervision Division" (CSD) | Regulator Management | created | yes | s1_regulator_dialog.png |
| Sector "Co-operative Financial Institutions", sub-sector "Community Co-operatives", category "Savings and Credit Co-operative" | Master Configuration | created; sector regulator corrected by Edit | yes | s1b_sector_edit.png |
| Form "Co-operative Licence Application": required text field, required table "Three-year financial projections (XCD)" (Year 1/2/3 choice, Members, Total assets), required file field | Form Builder | saved as draft | yes | s2_builder.png |
| Form published | Form Management | published | yes | s3_published.png |
| Fee "Co-operative Licence Application Fee", XCD 750.00, category scope | Fee Management | created | yes | s4_fee_dialog.png |
| Workflow "Co-operative Licence Approval" (Pre Application): step 1 Licensing Officer Review, step 2 Final Decision (Approver/Decision-Maker), approve action on each | Approval Workflows | created, published v1 | yes | s5_new.png, s6_published.png |
| Regulator placement of reviewer, approver, Finance | Employee Management > Edit profile | saved | yes | s7_profile_reviewer.png |
| Role "Finance Verification Officer" (Fee Management: View) | Role Management | created | yes | s8_role.png |

Required documents: no separate screen was found; the application's document step is fed by the form's file field (not verified further).

## Supporting evidence for existing cases (status NOT changed)
- F01-04/05 Workflow Designer (tracker: BLOCKED, "create function casts to a removed type"): in this environment a workflow was created, steps edited and version 1 published in the browser without that error.
- F01-01/02, F01-03, F08 fee configuration: create and publish paths worked as above.
These were setup actions, not full runs of each case's acceptance criteria, so they are supporting evidence only.

## Defects found (reproduced in the browser; not fixed here)
### D-ISO-02 Saving staff roles fails (high)
- Steps: Super Administrator > Employee Management > row actions > Edit roles > tick "Licensing Officer" > Save Roles.
- Observed: dialog stays open; server answers "operator does not exist: app_role = text" from sec_assign_user_roles. Reproduced twice. Screenshot s7_roles_reviewer.png.
- Same routine (identical fingerprint) and same column type exist in the live app (read-only check), so the live Save Roles is expected to fail the same way.
- Cause: the last statement compares user_roles.role (app_role) with profiles.role (text).
- Proposed fix (main project, database change, needs approval and rollback): in that statement compare ur.role::text = p.role. Rollback: restore the current definition.

### D-ISO-03 "Verify payments" cannot be given to any role (high)
- Steps: Role Management > Create Role > search "payment" or "Fee".
- Observed: Fee Management offers View, Create, Edit only. In the live app no role holds this permission (read-only check: 0), so only a Super Administrator can verify a payment.
- Cause: change 0087 added the permission to the new permission list only; the role screen reads the older list.
- Proposed fix: add the matching entry to the list the role screen reads (or point the screen at the new list) and define a Finance role holding it.

### D-ISO-01 No way to choose the working regulator (medium)
- Steps: Super Administrator with no regulator opens Approval Workflows.
- Observed: "No workflows for Apex Commercial Bank Regulatory Authority"; the New Workflow sector list holds only that regulator's sectors; nothing on screen changes the regulator. Fee Management files a new fee under the same auto-selected regulator (seen in the code; the on-screen result here was not conclusive because of the setup slip).
- Proposed fix: show the regulator chooser again for users who may work across regulators, or take the regulator from the chosen sector as the Form Builder does.

### Observations not investigated
- One request answered 400 while publishing the form (publish itself succeeded).
- Site settings read failed once on page load ("Failed to fetch"), then recovered.

## Why the journey stopped
- Applicant A chose the sector, sub-sector and category (15 sectors offered, "1 mandatory form(s) to complete") and pressed Proceed to Forms. The server refused: "REGISTRATION_HANDOFF_REQUIRED: A new licence application requires an approved registration handoff." (j1_select.png). No application was created.
- This is the product's rule, not a fault: an applicant must first complete the public registration (6 steps, with an emailed code), staff must approve it, and only then can an application start. Accounts created directly cannot apply.
- Needed before the journey can run here: (a) the QA code-reader switch row is missing in this draft (it is created by a database change, not by the example data), so the emailed code cannot be read; (b) no registration approval workflow exists for the new regulator; (c) registration through the public pages for two applicants (r2_account.png shows step 1).
- Step 2 items 1-9: not run. Step 3 (260 open cases): not run.

## Totals
Unchanged: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369). Journeys 0/26. Workbook unchanged.

## Later batches

- Batch 1 - licensing journey (registration to licence issue), 9 Dec 2026: `batch-1-licensing-journey.md`. The "why the journey stopped" section above is superseded: the registration workflow and code capture were set up and the journey ran end to end.
- Batch A - Partial and Blocked cases: `batch-a-partial-blocked.md`.
