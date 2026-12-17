# Web-user password-reset email

Rule: a reset email must offer a clickable one-time password-setting link; the screen must not claim email delivery without evidence. Only the newest unused link can be accepted. No password is emailed.

## Read coverage
- Institution Web Users (`WebUsersTab`): invokes `toggle-user-status`; now distinguishes email acceptance from failure.
- Employee Management (`UserManagement`): same reset handler; now distinguishes acceptance/failure and retains QA temporary-password flow.
- `toggle-user-status`: authorization, scope and QA checks preserved. Previously plain-text email and ignored send response; now branded HTML CTA and explicit acceptance outcome.
- Account creation (`create-web-user`, `accountSetupEmail`): already branded CTA; shared fallback was a span, now a clickable anchor. Both changed email handlers deployed.
- Shared `passwordSetupLink`: generates provider recovery links, keeps configured redirect and single-use semantics unchanged.
- Forgot Password: provider-managed recovery request with same-origin `/reset-password`; does not use the custom staff-reset email. No provider settings changed.
- Reset Password: explicitly handles code/token-hash/implicit recovery, rejects invalid newest links even if an older session exists, offers Request New Link. No security changes made.
- `complete-password-change`: uses caller's password-update route, clears forced-change flag only after successful password update. Unchanged.
- No password-reset background job or database command is invoked directly by these screens; custom email dispatch goes through existing send-notification/provider paths. Existing queued/sent records untouched.

## Verification
- 36 focused tests passed across six files, including reset email HTML, provider failure/QA withholding, existing reset-page and resend rules.
- Build log 2026-12-17T07:57:46Z: build OK.
- Python Playwright checked rendered reset email: CTA and fallback both exact links; clicking synthetic expired link opens running reset page with Request New Link. Screenshot under /tmp/browser/web-user-reset.
- Synthetic email content only; no real email, password reset, sign-in or account record changed. Browser received one unauthenticated 401 during reset-page initialization; page remained correct.
- Valid live emailed recovery flow and inbox delivery not exercised. This fix cannot revive an expired/already-used email link.
