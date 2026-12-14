# Exact-cell validation highlighting

Rule: only invalid cells should be highlighted; complete cells stay unmarked, and focus moves to the first actual missing cell.

## Code-read coverage

- NewApplication, ApplicationForms, PostLicenseApplicationForms and SubmittedForms (editable corrections): all render FormRenderer and inherit its exact cell keys, inline messages and styling.
- FormPreview and FormDetail: shared renderer; same validation display.
- PinnedPqForm, DeclarationQuestionnaire and LicenseActionDialog: shared renderer; same display without permission or persistence changes.
- EntityFilingForm: shared renderer with hidden actions; cell rendering inherits the change, but its separate filing submission rules were not changed.
- ViewReturnPage, ReturnReviewPanel, FormTemplateView, VersionHistory, SubmittedDeclarationView and LicenseActionFormViewer: read-only shared renderer, no Next validation journey.
- ApplicationReviewBuilder: read-only structured table pairs, not an input-validation path.
- RegistrationStepRenderer: separate field layout, errors keyed to each effective field name; no projection-table renderer here.
- FormBuilder, ReturnDetail and admin FormBuilder references do not directly render another editable FormRenderer table at the checked call sites.
- No background task or database function paints cell highlights. This change is display-only; persisted answers, submission authority and settled records are unchanged.

## Verification

42 related tests passed. Browser shared-renderer check verifies last two empty Year 3 cells alone have error borders/backgrounds; all completed numeric cells are aria-invalid=false. Next and skipped-section Submit focus Deposits in Year 3; correcting Deposits clears only its highlight. Common Next notice retained. Screenshot inspected; no records written or runtime errors. Build OK.

Only the shared renderer was exercised in-browser. Listed callers were code-read, not signed-in screen journeys; the reported applicant session remains unverified.
