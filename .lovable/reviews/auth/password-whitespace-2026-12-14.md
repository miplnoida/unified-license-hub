# Whitespace-only new passwords

## Rule
A new password made entirely of whitespace is invalid regardless of its length or matching confirmation. Show a clear message before saving. Inspect without trimming meaningful passwords; existing passwords and sign-in remain unchanged.

## Code-read inventory and changes
- ResetPassword: length plus equality previously allowed spaces; now new and confirmation fields show inline whitespace errors, highlights and first-invalid focus before either save path.
- ChangePassword (ordinary and forced): same gap; same inline refusal added.
- Profile → Change Password: same gap; refuses new/confirmation spaces before current-password reauthentication or update. Current password remains unchanged to preserve access to existing credentials.
- /register/account UserAccountStep: length-only creation check allowed spaces; shared refusal now runs before sign-up. Existing verification and creation flow unchanged.
- ManageWebUsers staff creation: truthiness-only password check allowed spaces; shared refusal added before create-web-user.
- UserManagement temporary-password reset: shared refusal before reset command. Account creation generates passwords containing non-space characters and requires no change.
- PrimaryUserStep and PasswordSection: delegate validation to useRegistrationForm, whose PASSWORD_REGEX requires uppercase/lowercase/digit/special; already refuses whitespace-only values.
- Designer registration: PreLicenseeRegistration required validation trims values and passwordError requires uppercase/lowercase/digit/special; RegistrationStepRenderer displays that validation. Already refuses spaces. registrationCredentials regression added.
- AuthContext signup passes passwords through unchanged; all user-facing callers identified above validate before calling it. Sign-in intentionally unchanged.
- Entity WebUsersTab creation/reset generates passwords with A1! and random content; already non-whitespace.
- ForgotPassword requests only an email, no new password input; not affected.
- complete-password-change checks server length 8–72 only; create-web-user checks truthiness and delegates to auth. These code-read checks do NOT establish whitespace refusal by the live auth service. No backend or security setting was changed under the standing restriction. This fix is screen validation, not certified server enforcement.
- No database function or background job renders these password-entry controls. Fixture/bootstrap tools are not user password entry and were left unchanged.

## Verification
47 tests passed across 7 files. Coverage includes 8/16 spaces, Unicode whitespace, matching whitespace on reset/change/profile, no save or reauthentication calls, required/mismatch rules, and meaningful passwords with surrounding spaces.
Running Reset Password browser check used a mocked recovery-verification response. Both 8 and 16 matching spaces show two inline messages and red borders, focus the new password, and send no password-update request. Meaningful password spaces remain intact. Screenshot inspected. Two unrelated unauthenticated reads returned 401; no page exception.
Build OK. No real password, account, record, permission, backend or email changed; nothing published. Real recovery and signed-in staff/account-creation journeys remain unexercised.
