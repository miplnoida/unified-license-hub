# Password update field validation

## Rule
Clicking Update Password with blank password fields must show each missing field's own message and highlight, not a generic fill-all-fields toast. Focus the first invalid field; typing clears only that field's existing message. Existing password rules and account security remain unchanged.

## Code-read inventory
- ResetPassword.tsx, /reset-password: previously generic toast; now both required messages, inline length/mismatch errors, highlights and focus. Recovery setup and exits unchanged.
- ChangePassword.tsx, /change-password: both forced and ordinary variants shared native required validation and toast-only length/mismatch checks; now explicit inline validation for both fields. Command and forced-change handling unchanged.
- Profile.tsx, Profile → Change Password: previously generic all-password-fields toast; now current/new/confirmation individual errors, highlights and focus. Current-password verification and update unchanged.
- ForgotPassword.tsx: requests a link with an email, no New/Confirm Password or Update Password; outside this password-update rule and unchanged.
- registration/PasswordSection.tsx and PrimaryUserStep.tsx: account creation, not Update Password; already show supplied field errors beside individual fields and red borders. Unchanged.
- publicRoutes.tsx, dashboardRoutes.tsx, routeHelpers.tsx, AuthContext.tsx, forcedPasswordGate.ts and passwordRecoveryExit.ts: recovery routing and forced-change gates do not validate mandatory password inputs; unchanged.
- complete-password-change/index.ts: accepts only new_password, validates length server-side; confirmation is a screen-only input. Unchanged. No job or database function renders this field feedback; no migration or backend change.

## Verification
- 28 tests passed across six files, including both empty reset fields, either empty field, independent correction, short/mismatch refusal, Profile and forced Change Password, recovery exit, resend and forced gates.
- Python Playwright at the running /reset-password page: recovery verification response mocked (no real session or account created), both errors visible with red borders, first-field focus, no generic toast, independent correction and focus on remaining empty confirmation. Screenshot /tmp/browser/reset-required/blank-fields.png inspected.
- Browser logged two 401 resource responses from unauthenticated app reads; no page exception. This is an isolated validation check, not proof of a real emailed recovery link or password save.
- No password was updated, email sent, genuine account used, or published app changed. Real emailed-link and signed-in Profile/Change Password journeys remain unexercised.
