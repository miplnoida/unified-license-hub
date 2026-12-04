# Submitted form answers missing for staff on Application Detail

## What is actually wrong (confirmed from the live records)

Only one application is affected: **APP-2026-002022** (the one open on your screen). The other 59 applications show their answers correctly.

- The applicant's answers are **not lost**. The submitted record for "Credit Union Pre-License Application FormM" still holds all 82 answers, on the correct form version.
- The Submitted Forms tab does not read that submitted record. It reads a working copy kept on the application itself, and for this application that copy is empty.
- The copy was emptied **after** submission. The history shows the applicant's screen changed the sector/category of the already-submitted application on 3 Dec 13:47 and again on 4 Dec 04:33–04:34. On the 04:33 change no forms matched, so the answers were moved to an archive slot; one minute later the form matched again, but the answers were never moved back.
- Staff access is not the cause: the reviewing account has full read rights, and every request on the page succeeded.

## Why it appeared now, after earlier fixes

Earlier fixes dealt with different causes (form version mismatch, access rules). This one comes from the "classification can be changed after submission" hole. That hole was closed yesterday (change 0071), so it cannot happen to another application. But this one application was damaged before the hole was closed, and its repair was prepared and deliberately left **not applied**, waiting for your separate approval. That is why the screen is still blank.

Two weaknesses remain and would let a similar symptom return in other circumstances:

1. When a form becomes applicable again after a classification change, archived answers are not put back.
2. The staff screen trusts the working copy only, and shows empty fields with no warning when it is empty, even though a submitted record exists.

## Steps

1. **Restore APP-2026-002022** using the repair already prepared (exact statements below). Moves the 82 archived answers back to where the submitted application held them and links the form requirement to the response the applicant actually submitted. This also clears the "forms and documents" blocker on final approval. No answer is edited; rollback is prepared.
2. **Put archived answers back automatically** in the classification-change rule when their form becomes applicable again (drafts and correction rounds only; submitted applications stay locked as now).
3. **Make the Submitted Forms tab and the decision summary read server-confirmed answers**: a read-only server lookup, limited to people already allowed to open that application, returns the working copy and, where it is empty, the applicant's submitted record for the same pinned form version. If neither exists, the screen says so plainly instead of showing an empty form.
4. **Regression checks**: tests for the answer-source choice and for archive-then-restore; read-only before/after comparison of all 60 applications (only APP-2026-002022 may differ); full test suite, build and lint baseline.
5. **Record** as DEF-E4-75 in the tracker with evidence.

Nothing else changes: saving, submission, payment, workflow routing, RFI, edit locking, maker-checker and access rules stay as they are.

## What I cannot verify myself

Signed-in screen checks as a staff member still need a QA staff session. After step 1 you can confirm directly by reloading the page you have open.

## Technical details

Step 1, exact SQL (from `.lovable/reviews/licensing-fix/APP-2026-002022-repair.NOT-APPLIED.sql`, each guarded by its expected before-state):

```sql
UPDATE public.application_form_requirements
   SET response_id = 'a4399028-147f-4bdb-92db-d1b9e0f7e70d', status = 'SUBMITTED', updated_at = now()
 WHERE id = '08ff0c8e-da54-4b70-a50b-e7ee3b892921'
   AND application_id = '79f29da9-4220-4f36-a978-eaf750bf9529'
   AND status = 'PENDING' AND response_id IS NULL;

UPDATE public.applications
   SET data = jsonb_set(
                jsonb_set(data, '{forms_data}',
                          COALESCE(data->'forms_data','{}'::jsonb)
                          || jsonb_build_object('75f8e526-951c-47be-b74a-2cddca8a5a70',
                               data->'retired_forms_data'->'75f8e526-951c-47be-b74a-2cddca8a5a70')),
                '{retired_forms_data}',
                (data->'retired_forms_data') - '75f8e526-951c-47be-b74a-2cddca8a5a70')
              #- '{form_version_ids,eb86a8a0-a913-40ff-bb6c-e26e9b1fe590}'
 WHERE id = '79f29da9-4220-4f36-a978-eaf750bf9529'
   AND data->'forms_data' = '{}'::jsonb
   AND (data->'retired_forms_data') ? '75f8e526-951c-47be-b74a-2cddca8a5a70';
```

Rollback: `.lovable/reviews/licensing-fix/APP-2026-002022-repair.ROLLBACK.sql`. Verified beforehand: archived answers are byte-identical to submitted response `a4399028`.

Step 2: `application_classification_update` — when a resolved template has no entry in `forms_data` but has one in `retired_forms_data`, move it back; audit count `restored_form_answers`. No change to authorization or the editability check.

Step 3: new `application_submitted_form_answers(_application_id uuid)`, security definer, gated by `can_read_application(auth.uid(), …)`, no anon execute; per template in `data.form_template_ids` returns `forms_data[tid]`, else the applicant's own `form_responses` row (`entity_type='application'`, same template, version equal to the pinned version, status submitted), with a `source` marker. Consumed by `ApplicationDetail.tsx` (Submitted Forms tab, read-only display only; the applicant save path keeps using `forms_data`) and `DecisionReadySummary.tsx`. Needed because the direct read rule on `form_responses` covers only four legacy roles, so a browser-side fallback would fail for licensing officers.

## Optional ideas (not part of this fix)

- Detach the stray draft of an unrelated Merchant Bank form created on this application after submission (third statement of the prepared repair).
- The licence type label on APP-2026-002022 still shows the old QA-B1 wording although the classification is Credit Union; correcting it is a business decision.
