# Telephone error deduplication

Finding: 50c01b5f-d26a-5bb3-99d1-fdfc2563f091

Rule: A telephone validation failure appears once per field, including after Next.

## Code inspection
- `CountryTelephoneInput.tsx`: computed a live issue and displayed it even when its parent indicated a validation error. Confirmed duplicate source. Now hides its own message while `invalid` is true; validation and red borders remain unchanged.
- `RegistrationStepRenderer.tsx`: phone controls receive `invalid={!!error}`; InteractiveField displays the parent error. Covered by the shared fix.
- `PreLicenseeRegistration.tsx`: Next computes country/phone errors and passes them to the renderer. Validation is unchanged; it is not another independent display.
- `PrimaryUserStep.tsx`: passes the telephone error flag and displays its parent error. Covered by the shared fix.
- `ContactInfoSection.tsx`: same parent-error pattern. Covered by the shared fix.
- `useRegistrationForm.ts`: computes fixed-step telephone validation errors; no duplicate display.
- `FormRenderer.tsx`: application telephone input does not display a separate internal issue; parent error and typing note are mutually exclusive. No change needed.
- No background job or database command renders this UI feedback; no changes to them were needed.

## Verification
- Component interaction regressions exercise invalid length and missing country before Next, after Next, repeated Next, and editing to clear the parent error.
- Existing telephone/password validation tests run alongside the new tests.
- Preview build log: build OK after change.
- Real browser: opened Register → Start New Registration, entered applicant name/street and selected a sector. Address Country returned “No options available”, preventing completion of the address step and reaching Telephone. Full registration-page browser verification is therefore NOT claimed.

No records, permissions, settings, example data, emails or payment actions changed.
