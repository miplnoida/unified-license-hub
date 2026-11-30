# Fix manual "Run detection", then Retests 4–10 and Batches A–D

Approve this to switch to build mode. Work starts straight away with no further planning round.

## 1. One scoring engine
- Change `detect_complaint_duplicates` so it no longer scores pairs itself. For each complaint in its window, it calls the canonical `generate_complaint_duplicate_candidates`, the same function the on-create trigger uses. That function already reads rule switches, weights and the threshold.
- Keep the permission check (`triage` / `view_all`). The function keeps its name, parameters and `{detected, ran_at}` result, so the app needs no change.
- Pair creation stays idempotent through the existing unique pair key. Existing linked, dismissed and merged pairs are never changed, and nothing is auto-linked, merged or deleted.
- Before applying, save the exact SQL and rollback to `.lovable/reviews/sql-e3-d3f1-detect.sql` and `.rollback.sql`.

## 2. Verify (browser, isolated QA complaints)
- Run detection on the existing QA complaints. Scores must equal the automatic scores, the linked pair must stay linked, and a second run must create 0 new pairs.
- Turn a rule off, or change its weight, in the app. A new QA pair scores without that rule, or with the changed amount.
- A QA Analyst without triage permission is refused.
- 0 external emails.
- Restore the original rules through the app.

## 3. Continue testing
Run Retest 4 (application correction, save and resubmit), then Retests 5–10, then Batches A–D. Record each defect and keep going. Update only the functional tracker.

## Unchanged
No real emails or publishing, and no changes to business records or historical decisions. D2, SEC-01 A/B/C and AML-CLOSE-08 stay as they are.
