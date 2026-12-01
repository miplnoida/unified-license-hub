# E4 Batch 1 — Safe Testing Environment and Shared Dependencies

Consolidated approval package. Baseline: E3 handover, defect register, functional tracker and Master Certification Workbook (75/369, 8/123, 0/26; offline regression 2,017/2,021). Existing workbook and defect IDs are reused; no new workbook, no repeat screen audit.

## 1. What was confirmed today (read-only)

| Area | Finding |
|---|---|
| Database | One database serves preview and the test server. It is marked non-production and the destructive certification reset is currently permitted (`cert_nonproduction_guard.reset_enabled = true`; `cert_reset_nonproduction_business_data_v1` exists). |
| Final email exit | All real email leaves through one shared sender (`_shared/email-provider.ts`, `sendEmailWithFallback`), used by `send-notification` and `send-registration-otp`. Two exceptions bypass it: `test-resend-email` and `test-smtp-email`. |
| DEF-E3-75 | `trg_notification_queue_qa_origin` still sets test-origin to "genuine" on any error and when the result is empty. |
| DEF-E3-84 | `send-correspondence` does not call the email sender. It records the dispatch as "sent" and creates an in-app notice, with no test-origin check. The thread-reply send path was not traced yet. |
| Direct sends | `send-notification` accepts a free-typed address from any signed-in user (Fit & Proper declaration screens) and checks only the address pattern and the stored row, not who is sending. `run-scheduled-reports`, `notification-digest-run`, `evaluate-prudential-early-warnings` and `notification-failure-sweep` call it with no origin context. |
| Retries | `notification-retry` and `notification-email-retry-worker` already withhold test-origin email. |
| Scheduled jobs | 42 scheduled jobs are active now, including hourly scheduled reports. Nothing is proposed to change here. |
| Open email rows | 800 email rows sit in "processing" (34 from December) and 72 in "failed". Not yet classified. |
| QA accounts | 6 blocked, 0 role assignments, 7 registry entries, sign-up code capture off. 46 older certification accounts exist on the company mail domain, not on a test address. |
| QA institutions | One exists (LIC-2026-000168 under the QA-B1 regulator). |
| File scanning | No scanning service address is configured, no scheduled job runs the scan worker, 25 scan jobs are pending and 79 files await scanning. The worker correctly refuses to release files. |
| Payments | 24 completed payments are recorded as simulated. The code that records them was not located in this review. |
| QA invitation | Fit & Proper invitation `42faa067` is in status SUBMITTED, expiry 8 Dec 2026. |

## 2. Proposed changes

Each item: source, root cause, change, impact, rollback, acceptance.

### A. Isolation

**A1. Test boundary (no change to the system).** Positive tests run only inside the QA-B1 regulator, with accounts on `@qa.olras.invalid`, all listed in the test-identity registry. Cross-regulator negative tests are read-only attempts against existing records, where a refusal is expected.

**A2. Switch off the destructive reset.**
- Source: `cert_nonproduction_guard` (one row).
- Root cause: reset tooling is permitted on a database that holds demo data.
- Change: set `reset_enabled` to false.
- Impact: the reset and the older certification-account tool refuse to run. Nothing else reads this flag in app or backend code.
- Rollback: set it back to true.
- Acceptance: the guard check refuses; record counts for applications, licences, complaints and examinations unchanged.

### B. Notification safety

**B1. DEF-E3-75 — unknown origin is held.**
- Source: `trg_notification_queue_qa_origin` (migration 0032, lines 28–31).
- Change: on error or empty result, mark the event as test-origin and write the reason in the existing `last_error` field. No new column.
- Impact: email for an unclassifiable event is withheld and visible on the notification screen; in-app notices still arrive.
- Rollback: restore the saved current definition.
- Acceptance: a forced classification error yields a held email row and zero sends; a genuine event still sends.

**B2. One sending decision for every direct send.**
- Source: `send-notification/index.ts` (direct email branch and event branch), `_shared/qa-suppression.ts`.
- Root cause: the direct branch does not consider who is sending.
- Change: one shared helper withholds email when the signed-in sender is a test identity, the address belongs to a test identity, or the stored row is test-origin. Lookup errors withhold.
- Impact: genuine senders unaffected.
- Rollback: redeploy the previous function version.
- Acceptance: a test officer sending a declaration request to a real-looking address produces zero sends; the same action by a genuine user is unchanged (checked by reading code and rows, not by sending).

**B3. Scheduled and derived senders carry their owner.**
- Source: `run-scheduled-reports`, `notification-digest-run`, `evaluate-prudential-early-warnings`, `notification-failure-sweep`.
- Change: pass the owning user or record to B2. Report schedules owned by a test identity never email. Does not fix DEF-E3-78 owner scope, which stays open.
- Rollback: redeploy previous versions.
- Acceptance: offline tests per caller. No scheduler is run or changed.

**B4. DEF-E3-84 — correspondence.**
- Source: `send-correspondence/index.ts`; thread-reply path to be traced first, read-only.
- Root cause: no test-origin check; dispatch recorded as "sent" with no delivery.
- Change: apply B2 before recording. A test-origin dispatch is recorded as held using an existing allowed status; if none fits, I stop and report instead of adding one.
- Rollback: redeploy previous version.
- Acceptance: a test officer's send creates a held dispatch, zero email rows and no "sent" status.

**B5. Test-send screens.**
- Source: `test-resend-email`, `test-smtp-email`.
- Root cause: they bypass the shared sender.
- Change: refuse test identities and test addresses; confirm the caller permission check.
- Rollback: redeploy previous versions.

**B6. Open email rows (no change).** Classify the 800 "processing" and 72 "failed" rows by origin and age, and confirm which worker can pick them up. Any cancellation comes back as a separate list for approval.

### C. QA accounts

- Reuse the supported account screen and `create-web-user`; no new mechanism. The 46 older certification accounts are not used.
- Accounts on `@qa.olras.invalid`: maker, checker, administrator, two applicants, two licensee Primary Users and one Secondary User (the licensee users are created through the existing Primary User screen, which also retests RC-03).
- Roles: existing standard roles only, minimum needed, maker and checker never the same person. No role definition is edited.
- Grants are made by a Super Administrator, because self-granting is blocked by design. The exact role list with ids, and the undo list, are saved before any grant.
- Passwords are random, never emailed, kept only in a private working file and deleted at close.
- Sign-up code capture is switched on only for the registration window and off afterwards.
- Rollback: block accounts, remove the listed grants, as in the E3 cleanup.

### D. Two QA institutions

- Institution A: existing QA-E3 Registration Applicant Ltd.
- Institution B: created through the normal registration, application and licence journey under QA-B1.
- Negative tests: users and assigned officers of A against B's records and the reverse. This closes the "no eligible out-of-scope test" gap behind DEF-E3-31 and DEF-E3-76 without touching a real institution.

### E. Scanning and payments

**E1. File scanning.** Two routes:
1. You supply a real scanning service address and key. No code change. Needed for certification of module 17.
2. A test-only stand-in that marks files uploaded by test identities as clean (and a standard test-virus file as infected) and refuses everything else, usable only while the environment is non-production.

With either route the worker is run on demand for named QA jobs only, so the 25 existing pending jobs are not touched. That needs one small change to `process-queue` (accept a job list). No scheduled job is added.

**E2. Simulated payments.** First step is read-only: locate the code that records a simulated payment and confirm no real gateway can be reached from the QA regulator. No change is proposed until that is confirmed. Staff payment visibility (RC-14) stays a business decision.

### F. E3 cleanup risks carried forward

Six blocked accounts and five older-style role rows remain; QA document role definitions remain without holders; invitation `42faa067` is already used; three expired sign-up codes kept as evidence; the access-token window from the cleanup has passed. No action proposed except reusing or replacing the accounts under C.

### G. Automated verification

Every script is classified into three groups and the table is added to the tracker:
- Offline (unit tests, static checks): run.
- Live read-only: run.
- Writes to the shared database (`verify-hardening`, database test suites, certification and reset tooling): not run. AML scripts stay frozen.

## 3. Order of work after approval

1. Save current definitions, exact change text and undo files under `.lovable/reviews/e4-b1/`. Stop if anything differs from this package.
2. A2, then B1–B5 with offline tests.
3. B6 and E2 read-only checks.
4. C accounts, then D institution B through the screens.
5. E1 by the chosen route.
6. Safety proof: for each producer (account creation, registration, application, payment, licence, complaint, correspondence, declaration request, password reset, retry, digest), a test action followed by a count of provider sends. Pass means zero sends, zero real recipients, in-app notices intact. Then the A-versus-B negative tests.
7. Offline regression compared with the four known failures; tracker, workbook and defect register updated.

## 4. Decisions included in this approval

1. A2: switch the destructive reset off (recommended).
2. E1: route 1, route 2, or both (recommended: route 2 now, route 1 before certification).
3. C: a Super Administrator of yours makes the role grants on screen, or you approve a one-time listed grant made on your behalf.

## 5. Not included

Publishing, real payments, external QA email, scheduler changes, D2, SEC-01 A/B/C, SEC-E3-01, AML-CLOSE-08/09, changes to existing business records, role definitions or demo data. DEF-E3-76, 77, 78 and the other functional defects belong to later batches.

## Technical details

- Database changes: one row update (A2) and one function replacement (B1), each as a single all-or-nothing change with an undo file.
- Backend functions redeployed: `send-notification`, `send-correspondence`, `run-scheduled-reports`, `notification-digest-run`, `evaluate-prudential-early-warnings`, `notification-failure-sweep`, `test-resend-email`, `test-smtp-email`, `process-queue`, plus the stand-in scanner if route 2 is chosen.
- Shared code: one helper added to `_shared/qa-suppression.ts`; tests added to the existing `_shared/qa-suppression_test.ts`.
- No new tables, columns, roles, policies or scheduled jobs.
