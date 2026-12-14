# Table validation timing

Rule: entering one cell must not introduce red messages across the unfinished table. Explicit Submit reports missing cells; existing Next checks remain. Correcting cells clears existing errors independently.

Cause confirmed by code: updating a table with any existing table-level/cell error rebuilt the entire table error map, introducing errors for untouched cells after an earlier validation attempt.

Change: table edits may remove resolved existing keys but never add new keys. An earlier structural message remains while structural/cell issues remain; the next explicit validation attempt refreshes messages normally.

## Cross-screen code audit
- New Application/continue: NewApplication.tsx uses shared renderer; fixed.
- Application Forms: ApplicationForms.tsx uses shared renderer; fixed.
- Post-Licence Forms: PostLicenseApplicationForms.tsx uses shared renderer; fixed.
- Applicant corrections and staff review: SubmittedForms.tsx uses shared renderer with readOnly based on editability; editable path fixed, read-only untouched.
- Standalone Form Detail and Form Preview: shared renderer; fixed.
- Personal questionnaire and public declaration: PinnedPqForm.tsx and DeclarationQuestionnaire.tsx share the renderer; fixed.
- Internal licence actions: LicenseActionDialog.tsx shares renderer; fixed.
- Canonical return filing: EntityFilingForm.tsx shares renderer with separate completion controls; shared typing path fixed, existing completion logic unchanged.
- Read-only application, declaration, licence-action and return reviews; template/version previews: SubmittedDeclarationView, LicenseActionFormViewer, ViewReturnPage, ReturnReviewPanel, FormTemplateView and VersionHistory use readOnly shared renderer. No editable-cell path or new validation trigger.
- ReviewAcknowledgement.tsx is a read-only answer display, not a typing-validation path.
- RegistrationStepRenderer.tsx renders registration fields/repeated rows, not FormRenderer projection tables. Its parent PreLicenseeRegistration handles individual field change/blur separately; no table-wide error rebuilding found. Unchanged.
- tableAnswerIssues is used only in FormRenderer for this presentation rule. No background job or database function generates these client-side red cell messages. No backend, permission, payment or settled-record changes made.

## Verification
37 focused tests passed: required-field, projection, Next/Submit, preview and timing checks. Browser shared-renderer check passed: typing before Submit has no cell errors; Submit reports missing cells and focuses the first; emptying a previously valid cell does not introduce a new error until Submit; corrections clear independently; zero accepted; complete form callback once. No live record writes.
Browser artifacts: /tmp/browser/validation-timing/check.py, out.txt, correction.png.
Build OK after code and test changes. Exact signed-in applicant application remains unverified: no approved existing synthetic session used, genuine account not used.
