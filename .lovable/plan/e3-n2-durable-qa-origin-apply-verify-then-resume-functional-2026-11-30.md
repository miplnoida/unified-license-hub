# E3-N2 durable QA origin: apply, verify, then resume functional testing

## 1. Migration (exact SQL in `.lovable/reviews/sql-e3-n2-qa-origin.sql`, rollback beside it; both written before applying)
- `qa_identity_registry (user_id pk, matched_email, source, recorded_at)`. RLS on; no anon/authenticated grants; service_role only. Rows are never deleted when a profile or auth user is deleted (no foreign key).
- `qa_identity_email_match(text)`: the same three patterns as `isQaEmail`.
- Trigger on `profiles` AFTER INSERT/UPDATE OF email → registers QA staff, applicants, licensee users and temporary test users. SECURITY DEFINER; writes nothing for non-QA emails.
- Backfill: current QA profiles, plus `979f8281…` (source `incident_e3_n2`).
- New column `notification_event_queue.qa_origin boolean NOT NULL DEFAULT false`, set only by a BEFORE INSERT/UPDATE trigger. The trigger ignores any value a caller sends and recomputes it as true when one of these is in the registry: `entity_id`, `payload.target_user_id`, any payload uuid (depth 1), or `auth.uid()`. It is also true when `entity_id` or `payload.regulator_id` is the QA regulator, or when `entity_id` is an application/complaint whose applicant/complainant is in the registry. Delayed dispatch reads the stored flag, so deletion afterwards cannot change it.
- `notification_enqueue_event` body is unchanged; the trigger covers every insert path.

## 2. Edge (deploy only `dispatch-notification-event`)
- `_shared/qa-suppression.ts` `isQaOriginated`: return true when the queue row's `qa_origin` is true. Otherwise check `qa_identity_registry`, then use the existing profile/application checks. The dispatcher passes the queue row's flag.
- Suppression stays external-email-only; in-app delivery is unchanged.

## 3. Verification (no real external email possible)
- SQL (read-only plus rolled-back transactions as super admin): enqueue with a QA entity_id → qa_origin true; with a real business user → false; caller-supplied `qa_origin=true` for a business entity → stored as false (spoof refused); authenticated user INSERT/UPDATE on the registry → permission denied.
- Delayed dispatch: the queue row for the deleted 979f8281 resolves as QA.
- Role grant/removal on a QA account through the admin UI → dispatch log email rows `skipped`, in-app rows `delivered`, 0 email rows sent to real admins.
- QA user creation/deletion: create one controlled `@qa.olras.invalid` staff user via the UI, change its role, delete it, then check dispatch rows.
- QA complaint creation and QA application submission are covered within the journeys below; email dispatches are checked after each one.
- Gate: if any non-skipped external email appears for a QA event, stop that path and report.

## 4. Functional testing (browser, QA records)
- Duplicate scoring: two QA complaints with the same phone → candidate score; disable "Exact phone match" → rescore → lower score; re-enable → restore.
- Application correction → save → resubmit; fee assessment persisted; Returns valid/invalid, due dates, comments, requests; appeal event log; Communications / Entity 360 / Fit & Proper (reuse B2); form preview validation; QA workflow publish/version/route with Officer as maker and Approver as checker, plus negative self-approval tests.
- Legacy-role dependency check for the Analyst and Officer: search `has_role` uses in policies/functions; no shared role changes.
- Batches A–D continue after that; the tracker is updated after each batch with cumulative counts out of 123, 369 and 26.

Constraints: no real email, no publishing, business records untouched, D2 / SEC-01 A/B/C / AML-CLOSE-08 unchanged.
