# FIL-2026-000001-1579 — review decision check (2026-12-17)

## Record (read-only)
- Submitted 2026-12-17 10:29 UTC by the institution's own user.
- **Accepted 2026-12-17 11:15 UTC by the owner's staff account** (audit `RETURN_REVIEW_ACCEPT`, id `b672bfac-fe52-44ec-8f4a-4bbaf65198b8`). Filing and version v1 are `ACCEPTED`, version locked, accepted version recorded, stage Closed, no blockers, no open requests.
- `return.approved` notification was queued and dispatched once (classified genuine — raised by the owner's own action, not by this check).
- The agent recorded no decision. A second approval is not possible: the server offers no decision on a closed filing.

## Approval Workflows → "Return Workflow"
- Belongs to Saint Lucia Financial Services Regulatory Authority, type `return`.
- No returns command reads the Approval Workflows configuration; return filings follow the fixed review steps (Submitted → Under review → Accepted / Rejected / Correction requested). This filing belongs to Apex Commercial Bank Regulatory Authority.

## Browser check (Preview, normal login, synthetic certification accounts)
- Returns Supervisor: queue shows the filing under Closed / Accepted and no longer under Submitted — intake; filing page shows Closed, Accepted, acceptance time, no Accept / Reject / Request correction / Start review buttons; submitted answers and every tab open; v1 ACCEPTED and locked.
- Institution user (temporary access, granted and revoked — `cert-secondary-accepted-view-regrant/-cleanup-2026-12-17.sql`, read-back REVOKED): page says the return has been accepted; Review submission shows "Return accepted" with both dates and no submit control.

## Corrections made (screen only)
- Staff filing page and Approval Workflows step card: status badges were placed inside paragraph text (browser warning) — fixed.
- Staff step panel: a decided filing now reads "Regulatory review completed" instead of "Regulatory review started".
- Institution review: an accepted return now reads "Return accepted" with the acceptance date.

## Seen, not changed (server decides; needs owner approval)
- A closed filing still offers staff "Assign owner".
- The Closed queue lists oldest filings first, so a newly accepted filing is found by search.
- Start review / Accept / Reject / Request correction were not exercised by the agent: no other submitted filing exists for this return, and creating one would add business records and notifications.
