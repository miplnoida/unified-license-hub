# Person-name sign restriction

Rule: signs must not replace a person's name. Full name cells in Board of directors and Senior management use the same person-name rule as standalone personal-name answers; legitimate hyphens/apostrophes/initials remain allowed. Non-name columns are unchanged.

## Read-through coverage
- NewApplication, ApplicationForms, PostLicenseApplicationForms and FormDetail render FormRenderer: typing guard and explicit validation now apply to their person-name inputs and table cells.
- EntityFilingForm, PinnedPqForm, DeclarationQuestionnaire and LicenseActionDialog render the same renderer; they inherit the same guard without changes to their write commands.
- SubmittedForms, SubmittedDeclarationView, ViewReturnPage, ReturnReviewPanel, FormTemplateView, VersionHistory and LicenseActionFormViewer use readOnly (or their existing editable flag). Existing stored/displayed answers are not rewritten.
- FormPreview uses the shared renderer; browser checked below. ReturnDetail/FormBuilder import but do not instantiate it.
- Dynamic registration uses RegistrationStepRenderer and PreLicenseeRegistration validation: both now use the personal-name helper.
- Fixed registration uses PrimaryUserStep/ContactInfoSection and useRegistrationForm validation: guarded first/last names and explicit validation added.
- Separate registration-builder FormPreview is disabled display-only; no name-entry change needed.
- register-pre-licensee server handler reads first_name/last_name and requires presence; not changed. This is a screen restriction, not a new server/security boundary. No backend or database changes and no background work added.

## Checks
71 tests passed across person-name, table, registration and existing form validation suites. Latest build entry: build OK.
Python Playwright at 1280×1800 on the real FormPreview route with mocked remote responses: symbols-only strings, plus signs and digits refused; sequential typing preserves a valid name while excluding plus; genuine hyphen/apostrophe name accepted; unrelated Title accepts plus; preview Submit succeeds. No page errors. Clipboard dispatch tested but browser-native paste with actual clipboard not independently exercised.
Unit tests: an existing symbols-only table answer blocks Submit and marks only its name cell; correction clears that error and submits. Required date rule unchanged.
No real-account signed-in filing journey repeated. No existing records modified, emails sent, permissions changed or publishing performed.
