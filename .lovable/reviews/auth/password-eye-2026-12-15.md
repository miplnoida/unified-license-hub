# Password visibility controls

Added a shared PasswordInput to account registration (both legacy sections and account step), Change Password and web-user creation. Each field starts masked; its accessible eye button toggles only itself without changing values or submitting. Existing login, Reset Password and Profile visibility controls stay unchanged; service-secret settings stay unchanged. Validation, commands, permissions and records remain unchanged.

## Verification
- 14 focused tests: visibility, controlled edits/ref, disabled state, required-field and whitespace-only regressions.
- Python Playwright on the running /register/account page at 1280×1800 and 390×844: hidden initial state, mouse and keyboard show/hide, independent confirmation, value preservation, no navigation, buttons inside their inputs; screenshot inspected.
- No page exceptions. Existing anonymous request 401 responses and desktop whole-page overflow observed; neither blocked password controls. Mobile page had no horizontal overflow.
- Signed-in Change Password/web-user creation journeys not exercised; no genuine account, account creation, password save, emails or publishing.
- Browser script and screenshots: /tmp/browser/password-eye.
