# Fix 4 of 12 — Returns filing workflow

No business rows change. Nothing reaches the app until the draft is accepted.

## What changes

1. RET-08 — A Preparer (membership capability "prepare filing") can open a return and attach evidence. Submitting, requesting an extension and requesting an amendment still need the submit capability.
2. RET-11 — Review actions (start review, accept, reject, request correction), amendment decisions and extension decisions also require the shared regulatory scope rule for the filing's institution, with the same permission each already checks. Super Administrators pass as before.
3. RET-12 — Accepting a version marks every earlier accepted version of that filing as superseded, so one accepted version remains. A period whose filing has an accepted version is not overdue while an amendment is being prepared. The metric series returns one value per metric per period: the accepted version, otherwise the latest submitted one.
4. RET-13 — Responding to a request works only for an open request of a respondable kind, requires the respond membership capability (Super Administrator excepted; no staff path), writes an audit record, and returns a clear error in every other case.
5. Filing screen — institution buttons carry a coverage label instead of a staff-permission gate: Request extension, Request amendment, Submit request → `returns_management.submit`; Upload evidence, Withdraw → `returns_management.upload_documents`. Showing or hiding them follows the institution membership capabilities already used on the page.

## Found before the change

- `returns_open_filing`, `returns_attach_evidence` and `returns_withdraw_evidence` call `returns_can_file_obligation`, which needs the submit capability. `returns_can_prepare_obligation` already exists and accepts the prepare capability.
- `returns_review_filing`, `returns_decide_amendment` and `returns_decide_extension` check only `returns_require(...)`. No returns routine calls `regulatory_scope_allows`.
- Accept sets the new version to ACCEPTED and repoints the filing; the earlier ACCEPTED version is left as it is. After an approved amendment the filing status becomes CORRECTION_REQUESTED, so every overdue reader treats the period as late again.
- `returns_metric_series` returns every SUBMITTED, UNDER_REVIEW, ACCEPTED and SUPERSEDED version, so one period can show several values.
- `returns_respond_to_request` accepts any kind (CORRECTION, RFI, COMMENT, AMENDMENT, EXTENSION), checks the submit capability instead of respond, writes no audit, and updates nothing without an error when the request is not open.
- On the filing screen the five institution buttons are wrapped in a staff-permission gate (`returns_management.submit`), and the panel is not given the membership capabilities, so a Preparer never sees Upload evidence.
