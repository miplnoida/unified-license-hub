## Technical details

### Migration `0103_returns_filing_workflow` (migration tool; `CREATE OR REPLACE`, grants kept)

- `returns_open_filing`, `returns_attach_evidence`, `returns_withdraw_evidence`: institution-side check becomes `returns_can_prepare_obligation`. Staff branch unchanged for open and attach; withdraw follows "Decisions recorded". Version must still be open for filing.
- `returns_staff_scope_require(_action, _entity_id, _regulator_id, _owner_id)` — internal helper: `returns_require(_action)` then `regulatory_scope_allows(auth.uid(), 'returns_management', _action, regulator, sector, sub-sector, entity, owner)`; refusal `42501` "outside your regulatory scope". Used by `returns_review_filing` (review / approve), `returns_decide_amendment` (approve) and `returns_decide_extension` (approve). Maker-checker rules unchanged.
- `returns_review_filing` ACCEPT: other versions of the same filing in ACCEPTED become SUPERSEDED in the same transaction (allowed by the existing immutability trigger; identity and provenance untouched), with an audit entry naming them.
- Overdue: one helper `returns_period_counts_overdue(filing status, accepted_version_id)`; a filing that has an accepted version is never overdue. Applied in `returns_overdue_sweep` (stages and first-run summary), the due-soon reminder in `returns_daily_run`, the queue view `v_return_filing_workflow_state`, `returns_entity_calendar`, `returns_new_return_options`, `returns_filing_queue`, `returns_entity_summary`, and the two supervisory counters (see "Decisions recorded").
- `returns_metric_series`: per metric and period, the value from the filing's accepted version; if none, from the highest-numbered SUBMITTED or UNDER_REVIEW version. Same columns, same access test as Fix 1. Existing filings that already hold two ACCEPTED versions are not edited; the series picks the filing's recorded accepted version for them.
- `returns_respond_to_request`: locks the request; refuses with distinct messages when not found, not open, or not a respondable kind; caller needs the `returns.respond` membership capability with entitlement, or is Super Administrator (no staff path); writes `RETURN_REQUEST_RESPONDED` to the audit log; notifies as the other request routines do.

### Frontend

- `FilingLifecyclePanel.tsx`: institution buttons become plain buttons with `data-rbac` labels as listed; new props carry the membership capabilities (`canSubmit`, `canPrepare`). Regulator buttons unchanged.
- `EntityFilingWorkspace.tsx`: passes the capabilities it already loads. The response box shows the server's error text.
- `SupervisoryDashboard.tsx`, `EntitySupervisoryStatePanel.tsx`, `useSupervisoryReadModels.ts`: overdue count may be null and is shown as "Unavailable".

### Deliverables under `.lovable/reviews/returns-prudential/`

`before-0103/` bodies and view definition, `rollback-0103.sql` (restores them, grants nothing), `fix-04-filing-workflow.md`, `verify-fix04.sql` with output. Test records only in the verification script, rolled back. One rule added to `drizzle/AGENTS.md`.

### Verification (draft data, synthetic, rolled back; plus unit tests and build)

- Preparer: opens a return and attaches evidence; submit, extension and amendment requests refused. Viewer refused everywhere.
- Scope: staff with the permission but no scope for the institution refused on review, amendment and extension decisions; in-scope staff and Super Administrator succeed.
- Amendment: accept v1, approve amendment, accept v2 → v1 SUPERSEDED, one ACCEPTED; while v2 is in preparation the period records no overdue stage and shows not overdue in queue, calendar and summary; metric series returns one row per period.
- Respond: open RFI/correction by a user with respond → recorded with audit; closed request, wrong kind, user without respond → clear errors.
- Action-coverage test, typecheck, full unit run against the current baseline (9 known failures).

### Notes

- RET-11 can remove decisions from staff who hold the permission but have no scope grant covering the institution. A read-only query listing such accounts will be provided for you to run before accepting.
- `returns_raise_rfi` and `returns_assign_filing` are not named in the fix and stay as they are.
