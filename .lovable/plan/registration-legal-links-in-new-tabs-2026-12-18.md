# Registration legal links in new tabs

## Requested change
On the public registration page, Terms & Conditions and Privacy Policy will open in separate browser tabs instead of a modal. Registration stays open with entered details and the consent checkbox unchanged.

## Confirmed current behaviour
- Registration uses the shared `PolicyConsent` display, which currently opens both documents in `PolicyDialog`.
- The managed public pages already exist at `/terms-and-conditions` and `/privacy-policy`.
- Application review also uses the shared consent display; its modal behaviour must remain unchanged.

## Implementation
1. Make registration consent links open the corresponding existing public pages in new tabs. Preserve their current appearance.
2. Leave application-review policy modals, consent wording, checkbox validation, publication checks and submission logic unchanged.
3. Keep legal content managed through Content Management; do not create or change legal wording, stored records or access rules.

## Technical details
- In `PolicyConsent`, branch link rendering on `kind === 'registration'` and use public paths from `policyPageByKey`.
- Use new-tab links with `target="_blank"` and `rel="noopener noreferrer"`; keep dialog buttons for application consent.
- Update the registration-specific consent test to check both link destinations and new-tab attributes, no modal and unchanged checkbox. Retain application modal coverage.

## Verification
- Run the relevant consent and policy tests and check the latest build result.
- In a signed-out browser, check both registration links open the correct public pages in new tabs, while the original page, entered values and checkbox state remain unchanged. Do not submit a registration or send emails.
- Verify application review still uses its existing modal behaviour.

## Scope
Presentation only. No database changes, account creation, notifications, publication, or AML/CFT work.
