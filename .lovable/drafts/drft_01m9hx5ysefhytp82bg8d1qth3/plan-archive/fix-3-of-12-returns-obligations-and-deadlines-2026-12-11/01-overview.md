# Fix 3 of 12 — Returns obligations and deadlines

Existing obligations, periods and filings are not changed. Nothing reaches the app until the draft is accepted.

## What changes

1. RET-05 — Obligations are derived automatically when a licence becomes active, and start on the licence's valid-from date (or the rule's effective date when that is later). Periods are created from that start, so a new licensee has no instantly overdue history.
2. RET-06 — "Re-derive obligations" reports the exact number created and closed, with a reason when nothing changed. The Entity Obligations Workbench shows "Obligations updated: X created, Y closed" or "No obligations changed: <reason>". The button sits behind PermissionGate on `returns_management.manage_config`, the permission the server checks.
3. RET-03 — One daily job opens periods that have ended, creates upcoming periods, sends one "due soon" reminder per period, and runs the overdue sweep.
4. RET-04 — The overdue sweep records one event per stage per period: LATE (day 1), FOLLOW_UP (day 7), ESCALATED (day 30). One notice per stage. ESCALATED opens exactly one prudential escalation for the institution, linked to that filing period; it also appears in the Escalation Hub.

## Decisions already taken

- First run: stages a late return has already passed are recorded as a baseline, with no notice and no escalation. Only stages reached after the first run act.
- First run also writes one summary to the job log (audit entry `return_overdue_sweep / BASELINE`) listing every return already 30+ days late, for manual supervisor review. The same list is copied into the review note for this draft's synthetic run.

- Day-30 escalation: one prudential escalation per filing period, never duplicated on later runs. If the return is filed afterwards the escalation stays open for a supervisor to close; nothing closes it automatically.

- "Due soon" reminder: 7 days before the due date by default, read from one server-side setting so it can be changed without a code change; no new screen. It uses the existing "Return Due Reminder" template and channels (Returns → Notification templates, event `compliance.return_due`) and is sent once per period.
