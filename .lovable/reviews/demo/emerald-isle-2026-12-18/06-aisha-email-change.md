# Aisha email replacement — executed and verified

- Account: `c4a8a2ff-e2d2-4b69-acde-9ba20be331ec`.
- Institution: `5aad857e-894a-4aa2-890b-0796bb963e5a` (Emerald Isle).
- Original profile/sign-in email and QA registry `matched_email`: `aisha.greenaway-cole@qa.olras.invalid`.
- Requested email for all three: `aisha.greenaway-cole@yopmail.com`.
- Read-only preflight: current addresses agree, account is QA-registered, no destination account found.
- Password, user ID, roles, Primary User membership and business records must not change.

## Limited service update approved (owner, 2026-12-18 09:45 UTC)
Only `manage-web-user` and its local email helper change. Existing edit, scope and second-factor checks remain. The boundary exception requires Super Administrator authority, the exact account and institution, durable QA registration and the exact approved address pair. Other accounts/domain addresses do not receive an exception.

The registry recipient address changes before sign-in so address-only outgoing notifications remain suppressed. The command calls the administrative confirmed email update, not an email-delivery, password-reset or confirmation-message routine.

## Execution and rollback
After explicit approval, deploy only `manage-web-user`, then use its authorised `change_email` operation as Super Administrator. Read back profile, sign-in and QA registry; verify the website user listing and access. Capture memberships/roles and notification evidence immediately before execution.

Rollback uses the same operation/account with the original address. Keep QA registration throughout. If profile save fails, restore sign-in and registry; if restoring sign-in fails, retain suppression of the new address. Inspect all three stores before retrying. Never directly edit authentication rows or delete the identity.

The authorised command succeeded on the published website at approximately 09:48 UTC. Profile, sign-in and registry recipient now agree on `aisha.greenaway-cole@yopmail.com`. No duplicate account was created.

## Checks completed
14 tests passed across the existing employee email-change tests and new presentation tests: exact target/destination, rollback direction, wrong account/institution, missing QA registration, non-Super-Administrator caller, unrelated destination/original address, and recipient-address notification suppression. Build check after the code change: build OK (2026-12-18 09:44 UTC).

## Live verification
- Service update: only `manage-web-user`, successful; source SHA-256 `0d8a99db231fb4ee58c710103851bbcfbe24da9e0a755a723a3d03dc89bbe554`.
- Public authentication administrator source reviewed: `adminUserUpdate` changes the confirmed email and identity without calling mail send/notification routines; no shared auth settings changed. Source: https://github.com/supabase/auth/blob/master/internal/api/admin.go (read 2026-12-18).
- Published `/admin/web-users`: existing Aisha row showed original address before command, replacement after reload; Primary/Active preserved.
- Fresh browser context: new address signed in using the unchanged existing credential; `/entity/profile` displayed Emerald Isle and two authorised users; `/licenses` displayed `LIC-2026-000172`.
- Read-back: profile, auth email and QA `matched_email` all equal requested address; same account/institution/status.
- Membership `fdb56996-1ac2-42b1-9e50-bd8feb492aab` unchanged (APPROVED, role `7e1cbb4a-b052-4fc5-bc7c-8e479029e542`, original `updated_at` 08:04:55.638475 UTC); no `sec_user_roles` rows before or after.
- No application notification or email-dispatch rows to either address since owner approval. Available auth logs show successful requests/login and no email-send event in the checked result. This is service/log evidence, not mailbox inspection.
- Regression tests re-run: 14/14 pass. Prior source build check passed; no application source changed during execution.
- Evidence: `/tmp/browser/aisha-email/check.py`, `updated-user.png`, `institution-access.png` (no credentials stored).

Failure-compensation branches and mailbox contents were not exercised/inspected. No failed command, password change, permission change, unrelated record change or full app publishing occurred.