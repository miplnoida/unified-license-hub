# E3 continuation — renewal notice safety, licensing lifecycle, variation fix, remaining modules

One approval of this plan releases every step below. Work then runs straight through with no further planning round. Deadline: workbook and module-wise report by 3:45 PM IST, final 4:00 PM IST.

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
2. Mark the 18 existing rows as withheld (data change A below). Nothing is deleted; the original error, status and retry time are kept inside each row.
3. Notice sender: check test origin before the template check for email, so a test email row is always written "skipped — test" whatever the template state. In-app behaviour unchanged.
4. Manual resend: refuse an email resend when the stored row is test-originated, before it is marked "processing".
5. Add unit tests: test origin wins over a template failure; a licence owned by the QA regulator is test-originated; a genuine event still goes to the template check and sends.
6. Verify read-only: 18 rows withheld, 0 sent, no retry candidates, no system-health event, genuine notices of the same period unaffected.
7. Do NOT change the renewal template (DEF-E3-17 stays open and recorded).

### 2. Variation fix (change B below)
Apply, then retest "Open variation" in the browser as QA Officer; decide it as QA Approver (maker-checker).

### 3. Complete the lifecycle on APP-2026-002020 / LIC-2026-000168
All through the normal screens, QA records only.
1. Confirm the Super Admin session. If the browser session is not a Super Admin, I ask you once to sign in again in the preview; no real staff password or permission is touched.
2. Record whether approval is meant to create the Primary User automatically (read the approval function and the access-request design) — finding logged either way.
3. Create a QA Primary User (`@qa.olras.invalid`) for the QA institution through the entity access request route (submit → review → decide by a different officer, with authorisation letter).
4. Configure QA-B1 renewal and variation services with form and workflow, isolated to the QA taxonomy.
5. Licensee portal: sign in as the QA Primary User; confirm only its own institution and licence are visible; negative read-only checks against other institutions.
6. Renewal decision on the open renewal, after step 1 is proven; check every notice row is "skipped — test" and 0 emails sent.
7. Regulatory Returns: assign, file as licensee, review as regulator.
8. Stop any step at once if an email reaches a real address.

### 4. Independent module testing (run alongside step 3 whenever it waits)
Using existing QA records, real actions in the browser, with persistence, permission and cross-module checks: Complaints, Investigations, Enforcement, Appeals; Examinations, Findings, Remediation; Prudential; Risk Assessment (AML-CLOSE-08 untouched); Supervisory Planning; Fit & Proper (real assessment journey, not the QA workaround); Correspondence; Documents; Reports; remaining platform configuration.

### 5. Evidence — updated as each group finishes, not at the end
- Tracker `.lovable/reviews/functional-tracker.md` and `OLRAS_Master_Certification-E3.xlsx` (IDs, formulas, sheets preserved).
- Recorded separately: maker-checker approval PASS; licence issuance and linked records PASS; renewal creation PASS / decision pending; variation creation FAIL (until retested); missing Primary User and post-licence set-up; missing Fit & Proper configuration screen; Roles screen permission-removal defect (DEF-E3-11); E3-N7 near miss.
- Licensing, RBAC and Fit & Proper are not marked passed on partial evidence.
- Module-wise readiness report and rollback checklist delivered by 3:45 PM IST.

## Exact changes for approval

### A. Withhold the 18 existing notices (data only)
```sql
UPDATE public.notification_dispatch_log
   SET error_details = COALESCE(error_details,'{}'::jsonb) || jsonb_build_object(
         'reason','qa_origin_withheld_e3_n7',
         'e3_n7_original_status', status,
         'e3_n7_original_error', error,
         'e3_n7_original_next_attempt_at', next_attempt_at),
       status = 'skipped',
       error = 'qa_suppressed',
       next_attempt_at = NULL
 WHERE event_key = 'license.renewal_requested'
   AND entity_id = 'b69c4767-20c8-4d19-b314-e4e324ab3c81'
   AND status = 'failed'
   AND created_at >= '2026-12-01 05:44:00+00'
   AND created_at <  '2026-12-01 05:45:00+00';
-- expected: 18 rows (9 email, 9 in_app)
```
Undo:
```sql
UPDATE public.notification_dispatch_log
   SET status = error_details->>'e3_n7_original_status',
       error  = error_details->>'e3_n7_original_error',
       next_attempt_at = (error_details->>'e3_n7_original_next_attempt_at')::timestamptz,
       error_details = error_details - 'e3_n7_original_status' - 'e3_n7_original_error'
                                     - 'e3_n7_original_next_attempt_at' - 'reason'
 WHERE event_key = 'license.renewal_requested'
   AND entity_id = 'b69c4767-20c8-4d19-b314-e4e324ab3c81'
   AND error_details->>'reason' = 'qa_origin_withheld_e3_n7';
```
If the row's delivery state does not follow the status on its own, it is set to SUPPRESSED in the same statement and restored to RETRYING in the undo.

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
