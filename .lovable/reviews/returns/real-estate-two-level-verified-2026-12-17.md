# Real Estate return — two-level workflow, browser verification (2026-12-17)

Owner decisions (12:24–12:25 UTC): open 2027-Q1 early; mark the test accounts as test identities.

## Preparation (exact SQL preserved alongside)
- `real-estate-2027-q1-period-2026-12-17.sql` — one new period `f927d0fb-4db8-4288-a811-b19342066e40` (2027-Q1, 2027-01-01..2027-03-31, due 2027-06-29, SCHEDULED) for obligation `5b87565a-…`. Obligation row untouched. Rollback in file.
- `qa-registry-test-accounts-2026-12-17.sql` — `licensee_secondary_user@…` and `system_administrator@…` added to `qa_identity_registry` (source `owner_decision_2026_12_17`). Kept in place. Rollback in file.
- `cert-secondary-two-level-run-regrant/-cleanup-2026-12-17.sql` — temporary Filing User membership `c547e4af-…` on Manjeet Ray, audited; read-back after the run: REVOKED.

## Browser journey (normal UI only)
- Filing User: New Return → Manjeet Ray → Real Estate → 2027 → Real Estate Developer - Quarterly Return → 2027-Q1, due 2027-06-29 → Start Return. Draft `FIL-2026-000002-f001` / `18ba49c1-137d-4fc8-9e21-31f8d26d6f19`.
- All four sections answered, form completed, declaration accepted, Submit → Under review, locked.
- System Administrator: staff filing page showed "Apex Return Workflow — Published workflow v2 · 2 levels", current Level 1, no direct Accept. Approve Level 1 → Level 2 current, filing still Under review, not closed. Approve Level 2 & accept filing → Accepted, Filing closed.
- Step lines: `real-estate-two-level-browser-2026-12-17.txt`; screenshots `real-estate-two-level-*-2026-12-17.png`.

## Read-back
- Filing ACCEPTED at 2026-12-17 12:29:59.912931+00; instance `12de1c3a-bd9e-4c6e-ad45-55784d7e2b55` completed, pinned workflow `7143f132-…` version `f9d10e55-…` (v2); exactly two `approve` actions (12:29:58.56, 12:29:59.91).
- Earlier filing `FIL-2026-000001-1579` unchanged: ACCEPTED 2026-12-17 11:15:15.690785+00, no instance.
- Notifications: 5 queue events, all `qa_origin_state=qa`. Dispatch log after 12:26 UTC: email — 8 skipped `qa_suppressed`, 1 skipped `no_recipient_resolved`, **0 sent**; in-app — 8 delivered, 12 withheld (`qa_origin_non_qa_recipient`), 1 no recipient.

## Observations, not changed
- New Return lists every institution as "Entity" for this filer (institution names are not readable to it); the Real Estate institution was the 13th option.
- `entity_reporting_obligations.next_due_date` still shows 2027-03-31.
- Not exercised on Real Estate: reject, send back, correction (covered on FSRA filings earlier today).
