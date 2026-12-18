# Aisha email replacement — prepared, not executed

- Account: `c4a8a2ff-e2d2-4b69-acde-9ba20be331ec`.
- Institution: `5aad857e-894a-4aa2-890b-0796bb963e5a` (Emerald Isle).
- Original profile/sign-in email and QA registry `matched_email`: `aisha.greenaway-cole@qa.olras.invalid`.
- Requested email for all three: `aisha.greenaway-cole@yopmail.com`.
- Read-only preflight: current addresses agree, account is QA-registered, no destination account found.
- Password, user ID, roles, Primary User membership and business records must not change.

## Separate deployment approval required
Only `manage-web-user` and its local email helper change. Existing edit, scope and second-factor checks remain. The boundary exception requires Super Administrator authority, the exact account and institution, durable QA registration and the exact approved address pair. Other accounts/domain addresses do not receive an exception.

The registry recipient address changes before sign-in so address-only outgoing notifications remain suppressed. The command calls the administrative confirmed email update, not an email-delivery, password-reset or confirmation-message routine.

## Execution and rollback
After explicit approval, deploy only `manage-web-user`, then use its authorised `change_email` operation as Super Administrator. Read back profile, sign-in and QA registry; verify the website user listing and access. Capture memberships/roles and notification evidence immediately before execution.

Rollback uses the same operation/account with the original address. Keep QA registration throughout. If profile save fails, restore sign-in and registry; if restoring sign-in fails, retain suppression of the new address. Inspect all three stores before retrying. Never directly edit authentication rows or delete the identity.

No account writes, deployment or website sign-in verification have occurred for this request yet.

## Checks completed
14 tests passed across the existing employee email-change tests and new presentation tests: exact target/destination, rollback direction, wrong account/institution, missing QA registration, non-Super-Administrator caller, unrelated destination/original address, and recipient-address notification suppression. Build check after the code change: build OK (2026-12-18 09:44 UTC).

Deployment, real command compensation, authentication-service notification behaviour and published-site listing/fresh sign-in remain unverified. Before execution, verify authentication-service email-change notices are disabled or safely suppressed; do not assume application QA suppression controls identity-service mail.