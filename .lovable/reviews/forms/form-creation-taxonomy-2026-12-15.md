# Required form creation selections

## Rule and scope
A form with Sector, Sub-sector and Category selectors must not save with any of those selections missing. Form Name remains mandatory; Service stays optional. Owner explicitly chose screen checks only. No server, permission, scheduler, settled record or historical-form data changes.

## Read-code inventory
- `FormBuilder.tsx`: previously only Returns checked the three selections. All editor types that expose the selectors now use shared validation, inline errors, required marks, first-invalid focus and dependent-selection resets. Both hidden child selectors now remain visible but disabled until their parent is selected.
- `useSaveFormTemplate` in `useFormTemplates.ts`: browser mutation checks metadata before the first request, preventing other browser callers bypassing the page check.
- `FormBuilder` multi-sheet import: previously had Returns-only toast checks; now uses the same taxonomy validation before creating return templates or any form. Single-file import only stages fields; saving passes through the normal validated save.
- `FormManagement`, `PreLicenseForms`, `PostLicenseForms`, `FormTemplateView`, `VersionHistory`: creation/edit/history entry points all navigate to the same checked builder.
- `useForms.ts`: legacy saves and new-version helpers inspected; no active callers of its writing hooks found. Left retired code unchanged.
- `RegistrationFormBuilder.tsx`: separate `registration_form_configs` settings designer explicitly supports generic configurations with All sectors/All scope. Not an application-form template save; preserved that intentional settings behavior.
- `LicenseActionFormsPage`: maps existing templates to actions, not template creation. `FormsPackagesWorkspace`: links existing templates and manages concepts/packages; not template creation. Unchanged.
- Existing `form_save_draft`, `form_version_require_field`, and `form_schema_contains_field` definitions in migration 0090 inspected: concern schema/field saving, not template metadata creation. Server rules are unchanged as requested; screen checks are not server enforcement.
- No active background template-creation job found in the scanned functions; notification/version jobs do not create templates.

## Verification
- 45 tests passed across metadata, browser mutation guard, page save/import/permissions, field-required and form-version tests. Real Radix dropdowns exercised in page tests.
- Name-only saves refused across pre-license, post-license, returns and internal-license-action; missing individual selections and null/blank/none values refused; complete save preserved IDs and optional Service. Incomplete imports and browser mutations made zero server requests.
- Latest preview build after changes: build OK.
- Actual browser creation URL at 1280 x 1800 redirects signed-out visitors to Sign In. No approved existing synthetic staff session available: signed-in live creation was not exercised. Test saves use mocks; no real records created or changed.
- Not published. Existing nameless-taxonomy forms in the supplied screenshot remain untouched.
