# OLRAS release candidate: development, security and verification completion

You approved this at 06:58 UTC and added that the current database is for development and testing, with a separate production database to follow. That is now built in. Approving this card switches me from planning to building; I then go through all batches without stopping for routine approval.

## Where things stand (checked 26 December, 06:52–07:05 UTC, nothing changed)

| Check | Result now |
|---|---|
| Automated tests | 3,661 of 3,671 pass, 10 fail: 5 action-coverage, 3 permission-list, 2 AML/CFT. The 11th failure on GitHub is a missing search tool on its machine |
| Code-quality check | 163 entries above the recorded limit |
| Permission checks | 2 fail: 6 screens refer to permissions missing from the list; 1 Web Users action needs review |
| Build | Passes |
| Vulnerable libraries | 1 critical and many high advisories, all in third-party libraries |
| Data access scan | 8 findings, none critical or high. The deep security scan is from 4 December and out of date |
| Tables without row protection | 0 of 795 |
| Master cases | 364 pass (254 main, 110 isolated only), 2 partial, 3 blocked |

Four things your brief does not list:

1. **Two confirmed faults will stop Monday's testing.** Nobody can create an annual supervisory plan, because one bank's published rating is blank. Inspectors are refused the examinations list and schedule.
2. **The defect register is out of date.** The critical sign-up defect (DEF-E4-11), the open user-access review rule (DEF-E4-06) and the emailed temporary password (SEC-E3-01) are still marked open, but the live rules and code already contain corrections. I will retest these, not redevelop them.
3. **Email needs diagnosis.** The delivery log holds 1,779 emails still "processing" and 1,121 bounced.
4. **The database change history would carry test data into production.** About 50 of the change files add institutions, applications, accounts or payments, and 11 mention QA records. Some of these are harmless rules, but each must be checked before production is built from them.

## Batch 1: Security and access

- Fix the two faults above first.
- Retest every critical and high defect not formally closed against the live system. Close it with evidence or fix it.
- Review all 57 flagged actions one by one: real change, read-only, or screen-only. Real changes must be refused by the server, not only hidden.
- Correct the missing publication, content, prudential and settings permission entries to match what the server already enforces. No new rights for anyone.
- Update vulnerable libraries to fixed versions, then retest uploads, exports, documents and navigation. Where a fix needs a major version change, I test it separately and report it if it is not safe today.
- Test isolation with separate accounts: two regulators, in and out of sector, ended responsibility, institution user, applicant, signed out.
- AML/CFT portfolio exposure: reproduce it and prepare the smallest correction with tests, in an isolated draft only.
- Run fresh quick and deep security scans and account for every finding.

## Batch 2: Automated checks

- Resolve the remaining failures at their cause. No skipped tests, lowered limits or enlarged baseline.
- Fix the 163 code-quality entries.
- Pin the GitHub tools to fixed versions and install the missing one. This should let the skipped database checks run.
- Replay all database changes on an empty separate database and run the database and background-service tests there. If I cannot build that environment here, GitHub must prove it.
- The two AML/CFT failures: diagnose now; correct the tests only if the approved behaviour is independently established.

## Batch 3: Functional gaps in all 19 modules

- Work from open defects and the 110 isolated-only passes, in the order testers need them: Modules 05, 10, 12, 13, 14, 15, 01, then the rest. Module 11 stays frozen.
- For each module: every menu item opens for the right role, every action saves, reload keeps it, and the next role sees it.
- T01-04-A: find out whether policy simulation exists and works for non-AML policies; complete the missing part and run the full journey.
- Block "Auto-approve on timeout" for new use and label it as not available. No regulatory approval will ever happen by timeout.
- Email: find why messages are stuck or bouncing, fix the cause, and do not resend old messages to real people.

## Batch 4: Joined-up journeys

- Run the full licensing journey with separate applicant, officer, approver and Finance test accounts: registration through to portal, renewal and returns.
- Run finding → corrective action → enforcement, and complaint → investigation → outcome.
- E-04 escalation: set a short time limit on a QA workflow through the normal screen, let it genuinely pass, then check recipients and that the second run sends nothing twice.
- Performance: improve slow queries using evidence. No load test on the live system.

## Batch 5: Release candidate

- Repeat all checks and scans on the final version.
- Update the workbook and registers, with automated, agent-run and human QA results in separate columns.
- Build the production package (below) and rehearse it on an empty separate database.
- Write the manual testing guide for Monday, starting with Modules 01, 05, 10 and 12–15. The sample files are already done.
- Deliver the 13 items in section 17 of your brief as one collection in Files.

### Production package

- **Database:** all changes in order, able to build an empty database from nothing. Every correction made today is a saved change file; no manual fixes.
- **Master data:** regulators, sectors, categories, services, forms, fees, workflows, roles, permissions, templates and policies, exported as repeatable setup files. Anything not yet approved is listed, not included.
- **Left out:** QA-B1 and its institutions, QA users, test logins, simulated payments, test records, test-only settings and AML/CFT test drafts. An automatic check fails the package if any of these appear.
- **Setup instructions:** scheduled jobs, file storage areas, background services, sign-in settings, names of the secrets you must supply, email and domain setup, first administrator, go-live checks and rollback.

I leave the existing change files as they are, because they are the record of the current database. The package adds a clean-up and checking layer for production instead.

## What this plan cannot finish without you

| Item | Needed from you | Blocks release? |
|---|---|---|
| AML/CFT portfolio correction | Yes or no to merging the exact change I present | Yes, unless that report is excluded |
| Production database | You create it and give access; I prepare and rehearse everything up to that point | Yes |
| Real records | Decide which genuine applications, institutions, staff accounts and documents move to production. Nothing moves by default | Yes |
| Backup and recovery, 3 cases | A separate database to restore into; the new production database could serve before go-live | Yes |
| 20-session performance | A separate environment of suitable size | Yes, unless formally accepted |
| Education & Training: Fit & Proper | Decision | Only for that service |
| AI Investment: fee and Fit & Proper | Decision | Only for that service |
| APP-2026-002033 | Finance to verify the XCD 50 payment | Only for that application |
| PayPal | Sandbox account and signed payment confirmations | No, it stays off |
| GitHub result | I cannot confirm from here that I can read the run; you may need to share its number and status | Yes |

Aarti's and Anisha's approved settings were saved today. Each still has to sign in personally so the access can be confirmed.

## Rules I will follow

- **Database corrections go ahead without asking you each time**, as you instructed. The published site at olras.mishainfotech.com uses this same database today, so corrections also take effect there at once. Each one is tested in an undone transaction first, removes no data, and has an undo script.
- Existing functions, settings, business records and staff access are preserved. If a correction would remove access a real employee legitimately has, I hold that one item, tell you, and carry on with the rest.
- Only QA-B1 test records are used. No real applications, emails, charges or impersonation.
- No publishing, no database reset or restore, no change to the server size.
- A case is marked pass only after a real run on screen with a read-back.

## Progress and timing

- You get a checkpoint at each milestone, about every 30 minutes, without waiting for a reply. Evidence is saved as I go.
- The full test suite takes under three minutes, so I will not hold work to the nine-hour split. Real waits come from GitHub, the deep scan and the genuine escalation deadline.
- The first checkpoint will give a measured estimate for the rest. If the work is interrupted, it resumes from the saved tracker.

## Technical details

- Faults: `AnnualPlanNew.tsx` sorts `overall_rating` with `localeCompare` on null (Coral Harbour Bank). `dashboardRoutes.tsx` lines 366 and 480 gate examination lists on `prudential_supervision` only, while `can_read_examination` also accepts `inspection_management.view`.
- Permissions: reconcile `content_management.view/edit/preview/publish`, `enforcement_management.publish`, `prudential_supervision.approve`, `system_settings.edit` with the command that enforces each, then regenerate the disposition register with its own script.
- `verify-atomic-authz` flags `WebUsersTab.tsx:237`; confirm `manage-web-user` enforces authority itself before any allowlist entry.
- AML/CFT: `supervision_entity_in_scope` returns true for AML domains. The proposed correction is local to `supervisory_portfolio_internal` and its export and outcome totals.
- CI: replace `version: latest` for the Supabase CLI and Bun with pinned versions; provide `ripgrep` for `complaintWorkflowGuardrails.test.ts`.
- Database changes: additive migrations after 0407, one concern each, each with a rollback file.
- Dependencies: `cross-spawn`, `ws`, `dompurify`, `mammoth`/`xmldom`, `xlsx`, `lodash`, `es-toolkit`, `react-router`, `zod`. `zod` 4 and `react-router` 7 are major changes and are evaluated separately.
- Production package: `deploy/production/` with ordered migrations manifest, idempotent seed files, exclusion check, storage bucket, scheduled job, edge function and secret-name inventories. QA constants inside functions (for example the QA regulator id in `trg_notification_queue_qa_origin`) are reviewed so they are harmless in production.
- Tracker: `roadmap.md` and `.lovable/reviews/release-2026-12-26/`.
