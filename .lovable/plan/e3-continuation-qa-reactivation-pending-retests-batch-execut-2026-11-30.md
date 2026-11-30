# E3 continuation: QA reactivation, pending retests, batch execution

## 1. QA account reactivation (approved)
- Read-only check of the four qa-e1 accounts: roles, SEC role scope, suppression coverage; confirm QA Approver has no legacy admin.
- Replace disposable emails with controlled QA identities covered by the existing QA notification suppression; rotate passwords to generated values without sending email; revoke sessions; reactivate via the normal admin UI (toggle-user-status).
- Verify one sign-in per account and that no email record is sent (skipped rows only).
- Create controlled QA applicant and licensee identities only if a journey needs them, using the normal registration/provisioning UI.

## 2. Pending retests
1. Ownership/UBO blank names: trace the row's entity link; fix only a frontend/resolution defect; never edit ownership records.
2. Report registers: run as Super Admin and as a QA role with and without the report permission; confirm refusal for unauthorized.
3. Duplicate detection: toggle one mapped rule off/on in the UI, rescore, compare candidate scores; restore original state.
4. Application correction: QA applicant draft -> officer returns -> applicant corrects, saves, resubmits.
5. Fee: run assessment on QA application, confirm discount/exemption lines and persisted assessment; historical invoices untouched.
6. Returns: QA filing with valid and invalid data, due-date display, comments and requests.
7. Appeal event logging on a QA record.
8. Communications, Entity 360 timeline, Fit & Proper positions: reuse B2 evidence; only re-check what changed.
9. Form preview validation (D4) in browser.
10. Isolated QA workflow: publish, version, route, maker-checker with two distinct QA staff.

## 3. Batch execution
- Run remaining module journeys in parallel headless sessions on independent QA records; skip blocked features, continue others.
- Fix narrow frontend defects immediately and retest; any new DB/backend change is listed as a blocker for approval.

## 4. Reporting
- Update `.lovable/reviews/functional-tracker.md` after each batch: features /123, cases passed/failed/blocked/remaining /369, journeys /26, module-wise completion, defects fixed, blockers. Evidence mapped per case, no inflation.

## Constraints
No real email, no publishing, no edits to existing business records, D2 / SEC-01 A/B/C / AML-CLOSE-08 unchanged. Temporary super-admin test user's records removed via UI only. Deadline 1 Dec 2026 16:00 IST.
