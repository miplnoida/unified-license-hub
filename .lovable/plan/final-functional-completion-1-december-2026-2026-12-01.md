# Final functional completion — 1 December 2026

Deadline 4:00 PM IST; workbook and readiness report by 3:45 PM IST. Expected test-originated external emails: zero.

Your second file approves the work. This sheet only records the exact changes with your conditions folded in; approving it switches me to building and execution starts with step 1. There is no further planning round.

## Confirmed this morning (read-only)

- **E3-N6b:** the "email delivery failures" warning repeated at 15:01 UTC on 30 Nov to the same 3 real addresses (6 emails in total for E3-N6). No failed emails in the last 60 minutes, so it is not repeating now.
- The 11 "prudential breach" emails at 00:01 UTC today are the routine daily business alert (11 a day since at least 26 Nov). They are reported separately and left alone.
- **Receipt number cause:** the payment notice wording already copes with a missing receipt number (that sentence is simply left out). It fails only because the receipt number is also listed as mandatory, and the receipt is issued a moment after the payment completes. This affects real payments too.
- **New risk found:** when a notice fails 5 retries, a "repeated failure" warning is raised that names only the notice, not the test record behind it. It would reach real administrators. Closed in change 1.
- APP-2026-002020 is Submitted with no workflow attached; no "Pre Application" workflow exists for the test regulator.

## Approved changes, with your conditions

### 1. Test failures must not raise system-health emails (E3-N6, E3-N6b)
- The health monitor leaves confirmed test-origin failures out of the email and text-message failure counts.
- Genuine failures keep the same threshold (3 in 60 minutes), recipients, wording and timing.
- Rows whose origin cannot be established are not sent outside, and are not dropped: each run reports separate counts for genuine, test and unclassified failures in the monitor's own log.
- The test-origin check also follows a failed notice back to the record it was about, so "repeated failure" warnings from test notices stay inside.
- Checks: the existing failed test rows raise nothing (no email); an isolated test proves 3 genuine failures still raise the alert and that test rows never count.
- Undo: redeploy the three functions from saved version 171673e30.

### 2. Receipt number in payment notices (DEF-E3-08)
- The notice uses the real receipt number when one exists, from the payment or the issued receipt.
- When none is issued yet, the receipt sentence is left out as the wording already intends, and the transaction reference is carried separately as the payment reference. It is never labelled a receipt number.
- A detail is treated as mandatory only when the wording uses it outside its own "only if present" section.
- No payment, invoice, receipt or stored notice wording is changed. Old failed notices are not retried by hand, and test ones stay blocked on automatic retry.
- Effect on real users: genuine payment-received emails that fail today will start being delivered.
- Undo: restore the current payment rule, saved word for word, and redeploy the notice dispatcher from 171673e30.

## Run order

1. Save both changes and undo files, apply, run the checks above.
2. Before each journey: confirm its notices are recognised as test-origin. After each: record events raised, emails suppressed, in-app delivered, emails sent, failed or pending.
3. Create and publish the test-only Pre Application workflow (test regulator and category; test officer as maker, test approver as checker).
4. APP-2026-002020: routing, maker action, checker approval, remarks, history; refusals for self-approval, test analyst, signed-out caller and editing while submitted.
5. Licence issue, Entity 360, public register, licensee sign-in; then renewal and variation with the fee assessed, stored and paid by simulated payment; D1 checked on a real stored test assessment.
6. Remaining modules in your order A to J, at least one real write journey each, more as time allows; pending Retests 4–10, Batches A–D and B2 retests.
7. Screen-side defects fixed and retested as found: DEF-E3-04, DEF-E3-05b, E3-REG-01 if screen-side, status refresh after resubmission.
8. Backend defects written up with exact change, impact and undo, not applied: DEF-E3-05, D3-F2, D3-F3, SEC-E3-01, scheduled-report owner scope, draft-save authorisation, duplicate-detection regulator scope, and anything new.
9. From 3:00 PM IST: reconcile tracker and workbook, then the ten deliverables you listed.

## Standing rules

- A test email to a real address stops that path at once; unrelated safe testing continues.
- Super-admin success is not evidence for ordinary roles. Read-only checks and screen loads are not write passes. Untested stays "Not tested".
- All 369 cases will not fit in the time left; counts will be the true ones.
- D2, SEC-01 A/B/C and AML-CLOSE-08 untouched. No app publishing, no scheduler changes, no shared role changes, no changes to existing business records, no real payments.
- Test accounts, form, fee, workflows, taxonomy and sign-up code mailbox stay in place; cleanup goes in the final checklist.

## Technical details

**Change 1**
- `notification-system-health-monitor/index.ts`: select adds `entity_type, entity_id, payload`; each failed row classified with `isQaOriginated` (error → `unclassified`); only `genuine` rows feed the SMTP/SMS thresholds; response and log add `{ genuine, qa_excluded, unclassified }`. Classification split into a pure helper with a Deno test.
- `_shared/qa-suppression.ts`: ids matching `notification_dispatch_log.id` are expanded to that row's `entity_id` and payload ids before the existing checks. Redeploy `dispatch-notification-event`, `send-notification`, monitor.
- Files: `.lovable/reviews/rollback-e3-n6-health-monitor.md`.

**Change 2**
- Migration `e3_def08_payment_receipt_number`, `public.trg_notify_payment()` only:
```sql
-- v_rcpt text;
SELECT receipt_number INTO v_rcpt FROM public.payment_receipts
 WHERE payment_id = NEW.id AND voided_at IS NULL ORDER BY created_at LIMIT 1;
v_rcpt := coalesce(NULLIF(NEW.receipt_number,''), v_rcpt, '');
-- reference arg: coalesce(NULLIF(v_rcpt,''), NEW.transaction_ref, v_ref)
-- payload: 'receipt_number', v_rcpt, 'payment_reference', coalesce(NEW.transaction_ref,'')
```
- `dispatch-notification-event/index.ts`, `missingTokensFor`: a declared token is not "missing" when every use of it in subject and body sits inside its own `{{#token}}…{{/token}}` section.
- Files: `.lovable/reviews/sql-e3-def08-receipt-number.sql`, `.rollback.sql` (current definition verbatim), `rollback-e3-def08-dispatcher.md`.
