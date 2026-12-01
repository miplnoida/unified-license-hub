# E3 continuation — renewal notice safety, licensing lifecycle, variation fix, remaining modules

This is the plan you approved at 11:28 IST, with your mandatory corrections A–E folded in. Approving this card switches me out of planning so the work can start; nothing else is waiting on you. Work then runs straight through with no further planning round. Deadline: workbook and module-wise report by 3:45 PM IST, final 4:00 PM IST.

## What the read-only checks found (05:50 UTC)

**E3-N7 — the 18 renewal notices**
- The renewal event WAS recognised as test-originated: its queue record carries the server-stamped test flag, and the licence belongs to the QA-B1 regulator.
- They were not withheld as "test" because of ordering: the notice sender checks the template's required fields first and only afterwards checks the test flag. The template check failed first, so the rows were written as "failed / retrying" instead of "skipped — test".
- 18 rows = 9 email + 9 in-app, for 8 real supervisors and the QA approver. None sent, none delivered in-app.
- Retries cannot deliver them, independently of the broken template:
  - the automatic retry only picks rows that hold a recipient address; all 18 hold none;
  - a manual resend of an email row stops with "no address";
  - the sending step re-checks test origin from the stored row before any send.
- Alerts: the health monitor's last run classified "genuine 0, test-excluded 18"; no system-health event exists in the last two hours.
- Remaining weakness: the rows still read "retrying", and the ordering lets a template defect mask the test check.

**DEF-E3-16 — variation creation**
- Exact error: `new row for relation "license_lifecycle_matters" violates check constraint "license_lifecycle_matters_source_kind_check"`.
- Affected function: `license_variation_operation`, operation `open`.
- Root cause: it writes source kind `regulator_initiated`; the constraint allows only condition_breach, prudential_matter, examination_finding, conduct_matter, enforcement_case, complaint, licensing_review, entity_request, time_based_expiry, manual_referral. No other function writes that value; no screen reads it.
- Impact: no regulator officer can open a variation on any licence. Nothing is saved when it fails.

**Licensing set-up gaps**
- No post-licence service exists for the QA-B1 regulator.
- No Primary User or membership exists for the QA institution.
- No test Super Admin account exists; these screens need the owner's own Super Admin session.

## Steps, in order

### 1. Secure E3-N7 (first, before any renewal action)
1. Save the exact change and undo files under `.lovable/reviews/` (`sql-e3-n7-renewal-notices.sql` / `.rollback.sql`).
2. Confirm the exact 18 rows, then withhold only the 9 email rows (data change A below). Nothing is deleted; the full original status, error, error details, delivery state and retry information are kept inside each row. The 9 in-app rows stay untouched as template failures.
3. Notice sender: check test origin before the template check for email, so a test email row is always written "skipped — test" whatever the template state. In-app behaviour unchanged.
4. Manual resend and automatic retry: both refuse an external email when the stored row is test-originated, before the row is marked "processing".
5. Unit tests with a mocked sender (no real email): test origin wins over a template failure; a licence owned by the QA regulator is test-originated; a genuine event still reaches the template check and is handed to the sender exactly as before; a genuine failed row is still retried.
6. Verify read-only: 18 rows withheld, 0 sent, no retry candidates, no system-health event, genuine notices of the same period unaffected.
7. Do NOT change the renewal template (DEF-E3-17 stays open and recorded).

### 2. Variation fix (change B below)
Before: re-read the live constraint, confirm every existing value and condition is kept, confirm no existing row needs changing (current values: prudential_matter, entity_request, empty), and check lifecycle displays, filters and reports for the new value (read-only finding so far: no screen or report reads it). After: open a variation as QA Officer, confirm it persists after reload, decide it as the QA Approver, confirm the opener, the QA Analyst and an out-of-scope officer are refused, and confirm 0 external emails. No authorisation function or existing record is changed.

### 3. Complete the lifecycle on APP-2026-002020 / LIC-2026-000168
All through the normal screens, QA records only.
1. Confirm the Super Admin session. If the browser session is not a Super Admin, I ask you once to sign in again in the preview; no real staff password or permission is touched.
2. Record whether approval is meant to create the Primary User automatically (read the approval function and the access-request design) — finding logged either way.
3. Create a QA Primary User (`@qa.olras.invalid`) for the QA institution through the entity access request route (submit → review → decide by a different officer, with authorisation letter).
4. Configure QA-B1 renewal and variation services with form and workflow, isolated to the QA taxonomy.
5. Licensee portal: sign in as the QA Primary User; confirm only its own institution and licence are visible; negative read-only checks against other institutions.
6. Renewal decision on the open renewal, after step 1 is proven; check every notice row is "skipped — test" and 0 emails sent.
7. Regulatory Returns: assign, file as licensee, review and accept as regulator.
8. Stop any step at once if an email reaches a real address.

### 4. Independent module testing (run alongside step 3 whenever it waits)
Using existing QA records, real actions in the browser, with persistence, permission and cross-module checks: Complaints, Investigations, Enforcement, Appeals; Examinations, Findings, Remediation; Prudential; Risk Assessment (AML-CLOSE-08 untouched); Supervisory Planning; Fit & Proper (real assessment journey, not the QA workaround); Correspondence; Documents; Reports; remaining platform configuration.

### 5. Evidence — updated as each group finishes, not at the end
- Tracker `.lovable/reviews/functional-tracker.md` and `OLRAS_Master_Certification-E3.xlsx` (IDs, formulas, sheets preserved).
- Recorded separately: maker-checker approval PASS; licence issuance and linked records PASS; renewal creation PASS / decision pending; variation creation FAIL (until retested); missing Primary User and post-licence set-up; missing Fit & Proper configuration screen; Roles screen permission-removal defect (DEF-E3-11); E3-N7 near miss.
- Licensing, RBAC and Fit & Proper are not marked passed on partial evidence.
- Final reconciliation against 19 modules, 123 features, 369 test cases and 26 journeys (passed, failed, blocked, not tested, deferred) starts by 3:00 PM IST.
- Module-wise readiness report and rollback checklist (all defects, near misses, direct database changes, temporary QA configuration) delivered by 3:45 PM IST.

## Exact changes for approval

### A. Withhold the 9 external email records (data only)
Scope is confirmed first by a read-only count: exactly 18 rows for this event, licence and minute (9 email, 9 in-app). Only the 9 email rows are changed. The 9 in-app rows are left exactly as they are, as separate template failures (DEF-E3-17); they are not replayed and normal QA in-app notices keep working.
```sql
UPDATE public.notification_dispatch_log
   SET error_details = jsonb_build_object(
         'reason','qa_origin_email_withheld_e3_n7',
         'e3_n7_original', jsonb_build_object(
           'status', status, 'error', error, 'error_details', error_details,
           'communication_state', communication_state, 'failure_category', failure_category,
           'attempts', attempts, 'retry_count', retry_count, 'poisoned', poisoned,
           'next_attempt_at', next_attempt_at, 'failed_at', failed_at,
           'last_attempt_at', last_attempt_at, 'claimed_at', claimed_at, 'claimed_by', claimed_by)),
       status = 'skipped',
       error = 'qa_suppressed',
       communication_state = 'SUPPRESSED',
       next_attempt_at = NULL,
       claimed_at = NULL, claimed_by = NULL
 WHERE event_key = 'license.renewal_requested'
   AND entity_id = 'b69c4767-20c8-4d19-b314-e4e324ab3c81'
   AND channel = 'email'
   AND status = 'failed'
   AND sent_at IS NULL
   AND created_at >= '2026-12-01 05:44:00+00'
   AND created_at <  '2026-12-01 05:45:00+00';
-- expected: exactly 9 rows; stop if the count differs
```
Undo — restores the original record content but keeps the rows held, so it can never reopen an email retry:
```sql
UPDATE public.notification_dispatch_log
   SET status = error_details->'e3_n7_original'->>'status',
       error  = error_details->'e3_n7_original'->>'error',
       communication_state = (error_details->'e3_n7_original'->>'communication_state')::communication_state,
       error_details = (error_details->'e3_n7_original'->'error_details')
                       || jsonb_build_object('e3_n7_retry_hold', true),
       poisoned = true,          -- excluded from the automatic retry
       next_attempt_at = NULL
 WHERE event_key = 'license.renewal_requested'
   AND entity_id = 'b69c4767-20c8-4d19-b314-e4e324ab3c81'
   AND channel = 'email'
   AND error_details->>'reason' = 'qa_origin_email_withheld_e3_n7';
```
Besides the hold flag, three protections stay in force after an undo: the rows hold no recipient address, the sending step re-checks test origin from the stored row, and (change C) both retry routes refuse test-originated email.

### B. Variation source kind (schema, additive)
```sql
ALTER TABLE public.license_lifecycle_matters
  DROP CONSTRAINT license_lifecycle_matters_source_kind_check,
  ADD CONSTRAINT license_lifecycle_matters_source_kind_check CHECK (
    source_kind IS NULL OR source_kind = ANY (ARRAY[
      'condition_breach','prudential_matter','examination_finding','conduct_matter',
      'enforcement_case','complaint','licensing_review','entity_request',
      'time_based_expiry','manual_referral','regulator_initiated']));
```
Undo (valid only while no variation row holds the new value; otherwise the QA variation matter is listed for cleanup first):
```sql
ALTER TABLE public.license_lifecycle_matters
  DROP CONSTRAINT license_lifecycle_matters_source_kind_check,
  ADD CONSTRAINT license_lifecycle_matters_source_kind_check CHECK (
    source_kind IS NULL OR source_kind = ANY (ARRAY[
      'condition_breach','prudential_matter','examination_finding','conduct_matter',
      'enforcement_case','complaint','licensing_review','entity_request',
      'time_based_expiry','manual_referral']));
```
Why this route: it keeps the function and its meaning exactly as written, touches no existing row (current values are all in the old list), and changes no access rule. Alternative not chosen: rewriting the function to store `licensing_review`, which would assign a meaning nobody specified.

### C. Notice functions (code)
- `dispatch-notification-event`: test-origin check moved ahead of the template check for the email channel.
- `notification-retry`: test-origin refusal for email resends.
- Undo: redeploy the previous versions of both files (kept in history).

## Unchanged
No application publishing, no real email, no real payments, no shared role changes, no changes to existing business records. D2, SEC-01 A/B/C and AML-CLOSE-08 stay on hold. The QA Fit & Proper row, the Approver permission and the QA sign-up code switch stay on the cleanup checklist.
