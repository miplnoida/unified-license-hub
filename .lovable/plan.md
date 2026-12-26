# OLRAS release candidate: development, security and verification completion

You approved this at 06:58 and 07:01 UTC; your production database rules are included. Pressing Approve on this card is what unlocks changes. I then work through all batches without routine approvals.

## Where things stand (checked 26 December, 06:52–06:58 UTC, nothing changed)

| Check | Result now |
|---|---|
| Automated tests | 3,661 of 3,671 pass, 10 fail: 5 action-coverage, 3 permission-list, 2 AML/CFT. The 11th failure on GitHub is a missing search tool on its machine |
| Code-quality check | 163 entries above the recorded limit |
| Permission checks | 2 fail: 6 screens refer to permissions missing from the list; 1 Web Users action needs review |
| Build | Passes |
| Vulnerable libraries | 1 critical and many high advisories, all in third-party libraries |
| Data access scan | 8 findings, none critical or high. The deep security scan is from 4 December and out of date |
| Master cases | 364 pass (254 main, 110 isolated only), 2 partial, 3 blocked |

Four things your brief does not list:

1. **Two confirmed faults will stop Monday's testing.** Nobody can create an annual supervisory plan, because one bank's published rating is blank. Inspectors are refused the examinations list and schedule.
2. **The defect register is out of date.** The critical sign-up defect (DEF-E4-11), the open user-access review rule (DEF-E4-06) and the emailed temporary password (SEC-E3-01) are still marked open, but the live rules and code already contain corrections. I will retest these, not redevelop them.
3. **Email needs diagnosis.** The delivery log holds 1,779 emails still "processing" and 1,121 bounced.
4. **The database change history would carry test data into production.** About 50 of the change files add institutions, applications, accounts or payments, and 11 mention QA records. The production installer must not repeat them.

## Batch 1: Security and access

- Fix the two faults above first.
- Retest every critical and high defect not formally closed against the live system. Close it with evidence or fix it.
- Review all 57 flagged actions one by one: real change, read-only, or screen-only. Real changes must be refused by the server, not only hidden.
- Correct the missing publication, content, prudential and settings permission entries to match what the server already enforces. No new rights for anyone.
- Update vulnerable libraries to fixed versions, then retest uploads, exports, documents and navigation. Where a fix needs a major version change, I test it separately and report it if it is not safe today.
- Test isolation with separate accounts: two regulators, in and out of sector, ended responsibility, institution user, applicant, signed out.
- AML/CFT portfolio exposure: reproduce it and prepare the smallest correction with tests, in an isolated draft only.
- Run fresh quick and deep security scans; account for every finding.

## Batch 2: Automated checks

- Resolve the remaining failures at their cause. No skipped tests, lowered limits or enlarged baseline.
- Fix the 163 code-quality entries.
- Pin the GitHub tools to fixed versions and install the missing one. This should let the skipped database checks run.
- Replay all database changes on an empty separate database and run the database and background-service tests there. If that cannot run here, GitHub must prove it.
- The two AML/CFT failures: diagnose now; correct the tests only if the approved behaviour is independently established.

## Batch 3: Functional gaps in all 19 modules

- Work from open defects and the 110 isolated-only passes, in the order testers need them: Modules 05, 10, 12, 13, 14, 15, 01, then the rest. Module 11 stays frozen.
- For each module: every menu item opens for the right role, every action saves, reload keeps it, and the next role sees it.
- T01-04-A: find out whether policy simulation exists and works for non-AML policies; complete the missing part and run the full journey.
- Block "Auto-approve on timeout" for new use and label it as not available. No regulatory approval will ever happen by timeout.
- Email: find why messages are stuck or bouncing, fix the cause, and do not resend old messages to real people.

## Batch 4: Joined-up journeys

- Run the full licensing journey with separate applicant, officer, approver and Finance test accounts: registration through to portal, renewal and returns.
- Run finding to enforcement, and complaint to outcome.
- E-04 escalation: set a short time limit on a QA workflow through the normal screen, let it genuinely pass, then check recipients and that the second run sends nothing twice.
- Performance: improve slow queries using evidence. No load test on the live system.

## Batch 5: Release candidate

- Repeat all checks and scans on the final version.
- Update the workbook and registers, with automated, agent-run and human QA results in separate columns.
- Build and rehearse the production installation package (below).
- Write the manual testing guide for Monday, starting with Modules 01, 05, 10 and 12–15. The sample files are already done.
- Deliver the 13 items in section 17 of your brief in Files.

### Production installation package

- **History kept:** existing database change files are not edited. Every correction made today is a new saved change file.
- **Nothing from testing gets created:** the installer builds the final structure and approved master data directly, instead of replaying steps that insert test records. A check then stops the installation if any QA account, test institution, simulated payment, test application, test-only setting or AML/CFT test draft appears.
- **Same result proved:** the installed structure, access rules and functions are compared with the current database, and every difference is explained.
- **Master data:** regulators, sectors, categories, services, forms, fees, workflows, roles, permissions, templates and policies. Unapproved items are listed, not included.
- **Starts switched off:** external notifications, scheduled workers and payment connections stay disabled during installation. Each is turned on by its own step after data and settings are verified.
- **Rehearsed** on an empty isolated database, then repeated to prove it is reproducible.
- **Real records:** a separate transfer process moves only records on a list you approve, with a trial run, counts before and after, and an undo step. Nothing moves automatically.
- **Setup guide:** file storage, background services, sign-in settings, names of secrets to supply, email and domain, first administrator, go-live checks and rollback.

## What this plan cannot finish without you

| Item | Needed from you | Blocks release? |
|---|---|---|
| AML/CFT portfolio correction | Yes or no to merging the exact change I present | Yes, unless that report is excluded |
| Production database | You create it and give access; I prepare and rehearse everything up to that point | Yes |
| Real records | The approved list of applications, institutions, staff accounts and documents to transfer | Yes |
| Backup and recovery, 3 cases | A separate database to restore into | Yes |
| 20-session performance | A separate environment of suitable size | Yes, unless formally accepted |
| Fit & Proper for Education & Training and AI Investment; AI Investment fee | Decisions | Only for those services |
| APP-2026-002033 | Finance to verify the XCD 50 payment | Only for that application |
| PayPal | Sandbox account and signed payment confirmations | No, it stays off |
| GitHub result | You may need to share the run number and status if I cannot read it | Yes |

Aarti's and Anisha's settings were saved today; each must still sign in personally to confirm access.

## Rules I will follow

- **Database corrections go ahead without asking each time.** The published site uses this same database, so they also take effect there at once. Each is tested in an undone transaction first, removes no data, and has an undo script.
- Existing functions, settings, business records and staff access are preserved. If a correction would remove a real employee's legitimate access, I hold that item, tell you, and carry on.
- Only QA-B1 test records are used. No real applications, emails, charges or impersonation.
- No publishing, no database reset or restore, no change to the server size.
- A case is marked pass only after a real run on screen with a read-back.

## Progress and timing

- You get a checkpoint at each milestone, about every 30 minutes, without waiting for a reply. Evidence is saved as I go.
- The full test suite takes under three minutes. The real waits are GitHub, the deep scan and the escalation deadline.
- The first checkpoint gives a measured estimate for the rest. Interrupted work resumes from the saved tracker.

## Technical details

- Faults: `AnnualPlanNew.tsx` sorts `overall_rating` with `localeCompare` on null (Coral Harbour Bank). `dashboardRoutes.tsx` lines 366 and 480 gate examination lists on `prudential_supervision` only, while `can_read_examination` also accepts `inspection_management.view`.
- Permissions: reconcile `content_management.view/edit/preview/publish`, `enforcement_management.publish`, `prudential_supervision.approve`, `system_settings.edit` with the command that enforces each, then regenerate the disposition register with its own script.
- AML/CFT: the correction stays local to `supervisory_portfolio_internal`, its export and outcome totals.
- CI: replace `version: latest` for the Supabase CLI and Bun with pinned versions; provide `ripgrep` for `complaintWorkflowGuardrails.test.ts`.
- Dependencies: `zod` 4 and `react-router` 7 are major changes, evaluated separately.
- Package: `deploy/production/` with a schema baseline generated from the full history, seed files, exclusion check, disabled-by-default switches, and inventories of buckets, jobs, functions and secret names. The migration ledger is marked so later changes apply on top. QA constants in functions such as `trg_notification_queue_qa_origin` are reviewed.
