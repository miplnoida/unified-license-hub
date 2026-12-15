# Mandatory form selection recheck

## Rule
An application form cannot be saved until Sector, Sub-sector, Category and Form Name are selected/entered. Missing selections must each show an inline error, even if no fields have been added. Service remains optional. Existing saved forms are not rewritten.

## Confirmed gaps and changes
- FormBuilder returned on an empty layout before running metadata validation. Both sets of errors now appear on the same Save attempt.
- The list merges legacy `internal` into `internal_license_action`, but old builder links and the shared guard exempted `internal`. Builder links now resolve the canonical type, and the shared guard no longer exempts legacy internal saves.
- This fixes future screen behavior only. The screenshot's existing rows were not changed or deleted. Their creation path cannot be established from the screenshot.

## Code-read coverage
| Place | Result |
| --- | --- |
| FormManagement Add/Edit and draft-version Edit | Route to checked FormBuilder; legacy list tab already normalized |
| PreLicenseForms and PostLicenseForms Add/Edit | Route to checked FormBuilder |
| FormTemplateView Edit and VersionHistory edit | Route to checked FormBuilder; old internal links now normalized |
| FormBuilder Save and legacy forms mirror | Both blocked before writes when selections are missing |
| FormBuilder single-file import | Adds sections only; final Save uses the guard |
| FormBuilder multi-sheet return import | Validates taxonomy before creating return/template records |
| useSaveFormTemplate | Shared guard runs before first server request, including legacy internal type |
| useForms legacy save/version hooks | No active callers found; retired, untouched |
| RegistrationFormBuilder | Separate generic registration configuration, explicitly offers All sectors/All scope; left unchanged rather than altering unrelated settings |
| LicenseActionFormsPage | Maps existing templates to actions; does not create templates |
| FormsPackagesWorkspace | Maps existing templates/field definitions into packages; does not create application-template metadata |
| perform-license-action and generate-application-ai-assessment functions | Template readers, not creators; unchanged |
| form_save_draft / form_version_require_field / form_schema_contains_field in migration 0090 | Field/schema validation, not template-metadata creation; server taxonomy rules not changed under the owner's screen-only choice |

## Executed checks
- 38 tests passed across formMetadataValidation, formMetadataSaveGuard and batch1FormBuilderAuth.
- Browser visited actual `/admin/forms/create` routes for pre_license, post_license, returns, internal_license_action, internal and fit_and_proper, with all remote service responses mocked.
- For each type: enter name, Save without fields, verify three inline errors and Sector focus; add Text Input, Save, verify errors remain and no record request occurs.
- Choose Sector, Save with missing children; choose Sub-sector, Save with missing Category; verify partial selections remain blocked. Each chosen selection clears its own message.
- No page errors. Screenshot inspected: each selector shows its own red border/message.
- Real authentication, existing production records, successful persisted creation and signed-in reopening were not exercised. No emails, account changes, server changes or publication.