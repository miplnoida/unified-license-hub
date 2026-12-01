# Final functional completion — 1 December 2026 (deadline 4:00 PM IST, report by 3:45 PM)

This is the approval sheet for the two backend changes you asked me to submit, plus the fixed run order. Approving it starts execution at once; nothing below needs another round.

## Checked this morning (read-only)

- **Second email incident, not previously reported (E3-N6b):** the same "email delivery failures" warning went out again at 15:01 UTC on 30 Nov to super_admin@, system_administrator@ and rohit@mishainfotech.com. Cause is the same 4 failed test payment emails. Total for E3-N6: 6 emails. No failed emails exist in the last 60 minutes, so it is not repeating now.
- The 11 "prudential breach" emails at 00:01 UTC today are the routine daily business alert (11 per day since at least 26 Nov), not caused by testing.
- **Missing receipt number (DEF-E3-08) cause confirmed:** the payment notice reads the receipt number from the payment row, which is empty. The receipt (RCT-2026-000120) is issued separately a moment after the payment completes, so the notice never has it. This affects every payment, not only test ones.
- APP-2026-002020 is Submitted (resubmitted 14:25 UTC), with no workflow attached. No approval workflow of the "Pre Application" kind exists for the test regulator; the only test workflow is the registration one.

## Changes for approval

### 1. E3-N6 — test failures must not raise system-health emails
- The health monitor will leave out failed notices that come from test activity before it counts email and text-message failures. It uses the same test-origin check already used for all other notices.
- Genuine failures are counted exactly as now, with the same threshold (3 in 60 minutes) and the same recipients.
- If the test-origin check itself cannot run for a row, that row is left out and logged. This is temporary for the certification window.
- Undo: redeploy the monitor from the current saved version.

### 2. DEF-E3-08 — receipt number in payment notices
- The payment notice will take the receipt number from the payment row, then from the issued receipt, then fall back to the transaction reference (the same fallback the payment screens already use).
- No payment, invoice or receipt record is changed. Only notices created after the change are affected.
- Effect to be aware of: real payment-received emails that currently fail for this reason will start being delivered to real payers and staff, which is the intended behaviour.
- Undo: restore the current rule, saved word for word before applying.

## Run order after approval

1. Save both changes and their undo files, apply them, then confirm with the existing failed test rows that the monitor raises nothing.
2. Create a test-only approval workflow (Pre Application kind, test regulator, test category) in the Workflow screens: maker step for the test officer, checker step for the test approver. Publish only this test workflow.
3. Continue APP-2026-002020: route it, maker action, checker approval, with refusals checked for self-approval, the test analyst and a signed-out caller.
4. Issue the licence; check Entity 360, the public register, licensee sign-in, then one renewal and one variation with the fee actually assessed and stored.
5. Remaining modules in this order, one real write journey each where test records allow it: Returns, Complaints to Investigations to Enforcement to Appeals, Examinations to Findings to Remediation, Prudential, Risk, Planning, Correspondence, Documents, Reports.
6. Frontend defects fixed as found: DEF-E3-04 (regulator switcher), DEF-E3-05b (currency label), E3-REG-01 (step name placeholder) if it is a screen-side cause.
7. Backend defects prepared with exact change and undo, not applied without your approval: DEF-E3-05, D3-F2, D3-F3, SEC-E3-01, scheduled-report owner scope, draft-save regulator and licence-type check, manual duplicate detection regulator scope.
8. From 3:00 PM IST: reconcile the tracker with the workbook, fill in Test, Feature and Journey IDs, results, defects and evidence, and write the module-wise readiness report. Both delivered by 3:45 PM.

## Rules that stay in force

- Any email to a real address stops testing immediately.
- Read-only checks are never counted as write journeys; one passed feature never passes a module; anything not run stays "Not tested".
- With about five and a half hours left, all 369 cases will not be run. The report will show true counts, and frozen AML items stay frozen.
- D2, SEC-01 A/B/C and AML-CLOSE-08 untouched. No app publishing. No changes to existing business records.
- Left in place until you say otherwise: test fee, test sector on public registration, test sign-up code mailbox.

## Technical details

**Change 1** — `supabase/functions/notification-system-health-monitor/index.ts`, delivery-failure block:
```ts
import { isQaOriginated } from "../_shared/qa-suppression.ts";
// select adds: entity_type, entity_id, payload
const genuine: any[] = [];
for (const r of fails || []) {
  const qa = await isQaOriginated(admin, r.entity_type, r.entity_id, r.payload)
    .catch((e) => { console.error("qa origin check", e?.message || e); return true; });
  if (!qa) genuine.push(r);
}
const email = genuine.filter((r) => r.channel === "email");
const sms = genuine.filter((r) => r.channel === "sms");
```
Thresholds, event keys, payloads and idempotency suffixes unchanged. Files: `.lovable/reviews/rollback-e3-n6-health-monitor.md`.

**Change 2** — migration `e3_def08_payment_receipt_number`, `public.trg_notify_payment()` only; trigger, events and all other payload keys unchanged:
```sql
-- added declaration: v_rcpt text;
SELECT receipt_number INTO v_rcpt FROM public.payment_receipts
 WHERE payment_id = NEW.id AND voided_at IS NULL ORDER BY created_at LIMIT 1;
v_rcpt := coalesce(NULLIF(NEW.receipt_number,''), v_rcpt, NULLIF(NEW.transaction_ref,''), '');
-- notif_enqueue reference argument: coalesce(NULLIF(v_rcpt,''), v_ref)
-- payload: 'receipt_number', v_rcpt
```
Files: `.lovable/reviews/sql-e3-def08-receipt-number.sql` and `.rollback.sql` (current definition verbatim).
