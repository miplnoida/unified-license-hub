# E4 Batch 1 — Safe Testing Environment and Shared Dependencies

Revised to the Conditional Approval of 1 Dec 2026 (12 corrections). Baseline: E3 handover, defect register, functional tracker and Master Certification Workbook (75/369, 8/123, 0/26; offline regression 2,017/2,021). Existing workbook, tracker, defect IDs and automated tests are reused.

## 1. Confirmed today (read-only)

| Area | Finding |
|---|---|
| Database | One database serves preview and the test server. It is marked non-production and the destructive certification reset is currently permitted (`cert_nonproduction_guard.reset_enabled = true`). |
| Final email exit | Real email leaves through `sendEmailWithFallback` in `_shared/email-provider.ts` (used by `send-notification` and `send-registration-otp`). `test-resend-email` and `test-smtp-email` bypass it. |
| DEF-E3-75 | `trg_notification_queue_qa_origin` records "genuine" on any error or empty result. |
| DEF-E3-84 | `send-correspondence` does not call the email sender; it records the dispatch as "sent" and creates an in-app notice with no origin check. Thread replies not yet traced. |
| Direct sends | `send-notification` accepts a free-typed address from any signed-in user and does not consider who is sending. Scheduled reports, digests, early warnings and the failure sweep call it with no origin context. |
| Retries | `notification-retry` and `notification-email-retry-worker` already withhold test-origin email. |
| Scheduled jobs | 42 active, including hourly scheduled reports. Not changed. |
| Open email rows | 800 "processing" (34 from December), 72 "failed". Not classified. |
| QA accounts | 6 blocked, 0 role assignments, sign-up code capture off. 46 older certification accounts exist on the company mail domain. |
| QA institutions | One (LIC-2026-000168, QA-B1 regulator). |
| File scanning | No scanning service configured, no job runs the scan worker, 25 scan jobs pending, 79 files awaiting scan. Files stay unreleased, as designed. |
| Payments | 24 completed payments recorded as simulated; the recording code was not located yet. |

## 2. Approved scope as corrected

### A. Isolation and reset (corrections 1, 7)

**A1. Destructive reset off — first action.**
- Source: `cert_nonproduction_guard` (one row). Change: `reset_enabled` to false. No record is deleted or altered.
- Rollback: set back to true. Acceptance: the guard check refuses; counts of applications, licences, complaints and examinations unchanged.

**A2. Test boundary.** Positive tests run only inside synthetic QA records with accounts on `@qa.olras.invalid`. No unauthorized write that could succeed is ever attempted against an existing business record.

### B. Notification protection at the provider boundary (corrections 2, 3, 10)

**B1. Three origin states.**
- Source: `trg_notification_queue_qa_origin` (migration 0032), `notification_event_queue`.
- Change: one additive nullable field holding `genuine`, `qa` or `unknown`, with a reason. Error or empty result records `unknown`. The existing true/false field is kept for existing readers; `unknown` is treated as held.
- Rollback: restore the saved function definition; the new field can stay unused.

**B2. Gate inside the shared sender.**
- Source: `_shared/email-provider.ts`, `_shared/qa-suppression.ts`.
- Change: `sendEmailWithFallback` requires an origin from every caller. `genuine` sends as today. `qa` is withheld. `unknown`, or a caller that supplies none, is held with the reason recorded on the notice row. This is the single decision point for direct sends, queued events, retries, scheduled notices and test sends.
- Preserving business email: `genuine` is confirmed when classification completed without error and found no test marker in sender, recipient or source record. One-time sign-in codes for non-test addresses stay `genuine`.

**B3. Callers supply origin.**
- Source: `send-notification` (direct and event branches), `dispatch-notification-event`, `send-registration-otp`, `notification-retry`, `notification-email-retry-worker`, `notification-digest-run`, `run-scheduled-reports`, `evaluate-prudential-early-warnings`, `notification-failure-sweep`, `create-web-user`, `toggle-user-status`.
- Change: each passes the signed-in sender, the stored row or the owning record so origin can be resolved. DEF-E3-78 owner scope stays open.

**B4. Test-send functions.** `test-resend-email` and `test-smtp-email` are routed through the same gate and refuse test identities and test addresses.

**B5. Acceptance without real email.** Offline tests with a mocked provider (extending `_shared/qa-suppression_test.ts`): each caller × `genuine` / `qa` / `unknown`, including lookup failure. Then controlled QA actions with before-and-after counts of provider sends. No genuine external email is sent as a test.

Rollback for B2–B4: redeploy the previous function versions.

### C. Open email rows (correction 4)

Read-only classification of the 800 "processing" and 72 "failed" rows by origin, age, event and which worker could pick them up. No retry, cancellation or modification. Result goes in the tracker; any action is a separate request.

### D. Correspondence (correction 5)

Read-only trace of every sending path: `send-correspondence`, thread replies (`useCorrespondence`, `correspondence_messages`), templates and dispatches. For each: source-record scope check, recipient authorization, delivery status recorded, audit entry. The origin gate (B2) is applied to `send-correspondence`. Any other fix found by the trace is reported with source and undo before being made; anything outside this scope comes back for approval. DEF-E3-79 and DEF-E3-84 updated with the results.

### E. QA accounts and grants (correction 6)

- New accounts on `@qa.olras.invalid`: maker, checker, administrator, two applicants, two licensee Primary Users, one Secondary User. The 46 older certification accounts are not used.
- One-time grants of existing standard roles, minimum needed, maker and checker separate. The exact list (account, role, role id, reason) and its undo list are saved before the grant. No role definition is changed.
- Passwords random, never emailed, kept in a private working file deleted at close. Sign-up code capture on only during registration, then off.
- Rollback: block accounts and remove the listed grants.

### F. Synthetic records for authorization tests (correction 7)

- Institution A: existing QA-E3 Registration Applicant Ltd (QA-B1).
- Institution B: new, under QA-B1, through the normal registration, application and licence journey.
- Second synthetic regulator (QA-B2) with one institution C, created through the existing administration screens, for cross-regulator tests.
- Negative tests run A against B, and QA-B1 against QA-B2, in both directions. Existing business records are only read.

### G. Document scanning (correction 8)

Route 1 only. Scanning is not bypassed and no stand-in is built in the shared database. Document upload and verification journeys stay blocked until you supply a scanning service address and key; I will then add them as secrets and run the worker for QA jobs. The 25 pending jobs and 79 waiting files are not touched.

### H. Simulated payments (correction 9)

Before any payment journey: locate the code that records a simulated payment, confirm which gateway setting is active and that no real gateway call is reachable from QA records. Read-only. If isolation cannot be confirmed, payment journeys stay blocked and the cause is reported.

### I. Automated verification (correction 12)

Scripts classified in the tracker as offline (run), live read-only (run) or writing to the shared database (not run). AML scripts stay frozen.

## 3. Order of work

1. Save to `.lovable/reviews/e4-b1/`: exact SQL, affected source files, deployment scope, before-state and rollback scripts. Stop on any scope discrepancy (correction 11).
2. A1.
3. B1–B4 with offline mocked-provider tests.
4. C, D and H read-only work.
5. E accounts and listed grants.
6. Controlled QA notification checks (B5).
7. F synthetic records, then the cross-scope negative tests.
8. Offline regression compared with the four known failures; tracker, workbook and defect register updated.
9. Evidence report and GO/NO-GO for Batch 2.

## 4. GO/NO-GO criteria for Batch 2

GO requires all of: reset refused; every sender path proven to hold `qa` and `unknown` and to send `genuine` in mocked tests; controlled QA actions produce zero provider sends and zero real recipients; maker, checker, administrator, applicant and licensee accounts sign in with only the listed grants; A/B and cross-regulator refusals observed; payment simulation isolation confirmed; no new regression failure. Document scanning is reported separately as blocked on Route 1 and does not by itself stop Batch 2 for other modules.

## 5. Not included

Publishing, destructive resets, real payments, external QA emails, scheduler changes, changes to existing business records, role definitions or demo data. D2, SEC-01 A/B/C, SEC-E3-01 and AML-CLOSE-08/09 stay on hold. DEF-E3-76, 77, 78 and other functional defects belong to later batches.

## Technical details

- Database: one row update (A1); one additive nullable field plus one trigger-function replacement (B1). Each is a single all-or-nothing change with an undo file.
- Backend functions redeployed: `send-notification`, `dispatch-notification-event`, `send-registration-otp`, `notification-retry`, `notification-email-retry-worker`, `notification-digest-run`, `run-scheduled-reports`, `evaluate-prudential-early-warnings`, `notification-failure-sweep`, `create-web-user`, `toggle-user-status`, `send-correspondence`, `test-resend-email`, `test-smtp-email`.
- Shared code: `_shared/email-provider.ts`, `_shared/qa-suppression.ts` and its existing test file.
- No new tables, roles, policies or scheduled jobs.
