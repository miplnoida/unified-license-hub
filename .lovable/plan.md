# E3 execution: verify retained backend changes, QA role minimisation, pending retests, batches A–D

## 1. Retained backend changes (verification only, no new deployments)
- toggle-user-status QA skip: read-only check that `isQaEmail` matches only `qa-eN-*@`, `agent-test+…@example.com`, `@qa.olras.invalid`; confirm no business profile email matches (SQL count).
- manage-web-user `replace_qa_email`: negative tests by API — QA Analyst token (no user_management.edit) gets 403; admin targeting a non-QA user gets 400; new address outside `@qa.olras.invalid` gets 400.
- Confirm responses/logs carry no password; QA reset writes no notification/dispatch row.
- Write exact rollback (previous function source from git) to `.lovable/reviews/rollback-e3-qa-functions.md`.
- Record the plaintext temporary-password email in `toggle-user-status` as security finding SEC-E3-01 in the tracker; no fix.

## 2. QA role minimisation (QA accounts only)
- Read effective permissions per account (sec_user_roles → permissions, legacy user_roles, profiles.role) and which code paths read legacy `user_roles` for these roles.
- Remove a legacy role from a QA account only if redundant with its SEC role; otherwise keep and document why. Supervisor: confirm no maker permissions. Approver: confirm no admin.
- Removal through the admin UI as the signed-in Super Admin; no global role or business-user change.

## 3. Pending retests 1–10 (browser journeys, QA records)
1. Ownership/UBO blank names: trace entity link; frontend fix only.
2. Report registers: Super Admin + QA role with and without permission.
3. Duplicate rules: disable/enable one mapped rule, rescore, compare, restore.
4. Application correction → save → resubmit.
5. Fee calculation and persisted assessment.
6. Returns: valid/invalid, due dates, form data, comments, requests.
7. Appeal event logging.
8. Communications / Entity 360 / Fit & Proper: reuse B2 evidence; re-check only changed paths.
9. Form preview validation.
10. Isolated QA workflow: publish, version, route, maker-checker (Officer maker, Approver checker).

## 4. Batches A–D
- Continuous module journeys; blocked features skipped, others continue; narrow frontend fixes retested immediately.
- Any genuinely new DB/backend change is listed for approval, not applied.

## 5. Report
Tracker updated per batch: features /123, cases passed/failed/blocked/remaining /369, journeys /26, module-wise completion, defects fixed, blockers. Evidence mapped per case.

Constraints: no real email, no publishing, business records untouched, D2 / SEC-01 A/B/C / AML-CLOSE-08 unchanged.
