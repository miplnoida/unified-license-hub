# E3: Ownership/UBO fix, E3-N2 fix proposal, retests 3–10, batches A–D

## 1. Ownership/UBO name lookup (approved, apply now)
- Change in `supabase/functions/_shared/report-generator.ts` `NAME_LOOKUPS`: after the licensee lookup, add `owned_party_id → owned_entity_name` from `parties.display_name`. It is used only when the licensee lookup leaves the name empty.
- The lookup still uses the caller's client, so RLS, regulator scope and entity scope are unchanged. No ownership rows are touched.
- Before deploying, write the exact diff and rollback (restore the previous file from git and redeploy `generate-report` and `run-scheduled-reports`) to `.lovable/reviews/rollback-e3-ownership-names.md`.
- Deploy `generate-report` and `run-scheduled-reports`, the two functions that import the shared file.
- Retest all 11 rows (no blanks expected, the other 9 names unchanged). Re-check access: Super Admin sees rows, QA Analyst 403, signed out 401, scoped staff 0.

## 2. E3-N2 durable QA origin (prepare and verify; deploy only after approval)
Cause: `isQaOriginated` reads live `profiles`. Once the temporary user was deleted, nothing marked the event as QA.
Proposed change, held until approved:
```text
qa_identity_registry (user_id pk, matched_email, recorded_at)  -- append-only, service_role/super-admin read
  ← trigger on profiles insert/update when the email matches the QA patterns
  ← backfill: current QA profiles + 979f8281 (from the dispatch log)
notification_enqueue_event: stamps payload.qa_origin = true when entity_id or any payload uuid is in the registry
dispatch-notification-event / isQaOriginated: payload.qa_origin === true → email withheld (in-app unchanged)
```
- Business notifications are untouched: the stamp applies only to registry members.
- Write the exact SQL, edge diff and rollback to `.lovable/reviews/sql-e3-n2-qa-origin.sql` (+ `.rollback.sql`). Verification after approval: temporary-user creation, role grant and removal, deletion, and dispatch of a delayed queued event.
- Until then, make no role grants, user creation or deletion that triggers `user.role_changed`.

## 3. Legacy roles of the QA Analyst and Officer
- Search the RLS policies and functions for `has_role(..., 'analyst'|'licensing_officer')` and `user_roles` reads. Remove the legacy role through the admin UI only if nothing depends on it. Skip this step if removal would fire `user.role_changed`, since that is blocked by §2.

## 4. Retests 3–10 (browser, QA records)
3. Duplicates: disable and re-enable one mapped rule, rescore, compare, restore the original state.
4. Application correction → save → resubmit.
5. Fee assessment calculated and persisted.
6. Returns: valid and invalid data, due dates, comments, requests.
7. Appeal event log.
8. Communications / Entity 360 / Fit & Proper: reuse B2 evidence.
9. Form preview validation.
10. QA workflow: publish, version, route; Officer as maker, Approver as checker; negative API tests for self-approval and unauthorized actions.

## 5. Batches A–D and tracker
Run the remaining module journeys continuously, skipping blocked items and fixing narrow frontend defects. Update the tracker with cumulative figures out of 123, 369 and 26.

Constraints: no real email, no publishing, no edits to business records, D2 / SEC-01 A/B/C / AML-CLOSE-08 unchanged.
