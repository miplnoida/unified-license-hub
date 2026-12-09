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