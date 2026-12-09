# Password recovery return to Sign In — 9 December 2026

## Version and scope
- Current branch already contains Isha's Reset Password exit fix in commit `36bc55bb9` (06:23 UTC); it was not missing from the current source.
- Forgot Password still sent both Back to Sign In actions to `/`, rather than `/login`, without clearing recovery state.
- Changed only the two recovery screens, a shared recovery-exit helper, focused tests and this task's roadmap/evidence. No account, password, business record, email, permission, backend, publication or certification status changed.
- Shared helper signs out locally, verifies there is no remaining session, and performs full navigation to the explicit destination. Errors keep the current screen open.
- Root AGENTS.md architecture note was attempted but refused by the size budget; no existing rules were condensed or changed.

## Verification
- `bunx vitest run src/test/resetPasswordExit.test.tsx src/test/forgotPasswordExit.test.tsx src/test/passwordResetResend.test.ts --maxWorkers=2`: 12 tests passed.
- Actual local browser, viewport 1151 × 618: expired-link screen → Back to Sign In → `/login`; password form visible; reload stays at Sign In.
- Direct signed-out `/dashboard` navigation is refused and lands at `/login?redirect=%2Fdashboard`.
- Expired-link screen → Request New Link → Forgot Password → Back to Sign In → `/login`.
- Forgot Password sent-link screen, with delivery request intercepted (no email sent), → Back to Sign In → `/login`.
- Isolated retained-recovery-session fixture (account-service requests intercepted; no actual credentials or account used): session exists before opening expired link; Back to Sign In clears it; `/login` displays password form; reload remains signed out.
- Browser runtime errors: none in either completed check.
- Preview log: `2026-12-09T06:32:42Z build OK`.

## Limitations
The actual two-email/reused-link journey was not performed: no real email sent and no genuine or QA password changed. Controlled fixture evidence is a regression check, not functional certification PASS. Existing 369-case tracker totals remain unchanged. No publish performed.
## Follow-up 06:38 UTC report ("still got this")
- Read-only finding: the reporter's reset link opened at 06:37:18 created a live reset session (method `otp`) that was never ended; the page reported "Invalid or Expired Link" for it.
- Cause 1: the sign-in client reads and clears the link from the address at app start; the lazily loaded reset page could miss both the address marker and the PASSWORD_RECOVERY announcement and report a valid link as invalid while its session stayed stored.
- Cause 2: any stored reset-link session counted as a full portal sign-in (Login, Home and route guards).
- Fix: `isEmailedLinkSession` (token `amr`); `AuthContext` ignores such sessions; `/reset-password` recognises a stored reset-link session as a valid link.
- Evidence: `/tmp/browser/link-session/check_link_session.py` (fixture, intercepted account service): valid link -> Set New Password; with the reset session still stored, /login shows the form, /dashboard is refused, Home stays public, reset tab stays usable; a password session still reaches /dashboard. Earlier exit checks re-run and passed.
- Not verified: the real emailed-link journey (no real email may be sent from here). The 06:37:18 session row was left untouched.
- Also: password links issued without a return page (land on Home) are sent to the password page by AuthContext; browser fixture check 6 passed.
