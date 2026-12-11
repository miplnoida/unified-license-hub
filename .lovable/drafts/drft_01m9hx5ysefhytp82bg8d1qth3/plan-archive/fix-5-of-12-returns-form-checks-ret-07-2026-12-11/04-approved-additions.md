# Approved additions

## 1. Reason when deactivating

- `returns_set_form_check_active(_check_id uuid, _active boolean, _reason text DEFAULT NULL)`.
- Deactivating: reason is trimmed and must be at least 10 characters, otherwise refused with "A reason of at least 10 characters is required to deactivate a form check". The reason is stored in the `RETURN_FORM_CHECK_DEACTIVATED` audit record with who and when.
- Activating: no reason needed; one given is stored but not required.
- Screen: Deactivate opens a confirmation with a required reason box (same 10-character rule, inline message); Activate is a plain confirmation.

## 2. Fields must exist on the published version and be numeric

- Field names of a return form live in the form version's saved layout (`form_versions.schema_snapshot` → sections → fields → `fieldName`, with the field type beside it). The existing 19 checks were created from that same source.
- "Currently published version" = the version of the form that is serving now: status published, start date reached, not ended, highest version number. A scheduled or draft version is not used. If the form has no version serving now, the command refuses with "This form has no published version".
- The total field and every added field must be found on that version and be a numeric type (number, decimal, currency, percentage, calculated number; the exact list is taken from the form builder's own type list during the build and written into the review note). Otherwise the command refuses and names the field: "Field '<name>' is not on the published version of this form" or "Field '<name>' is not a number field".
- The test runs on create and on every edit. Activate/deactivate does not re-test fields, so an existing check can always be switched off.
- `src/lib/returnFormCheck.ts` mirrors both rules; the dialog offers only numeric fields from the published version in its pickers and shows the same messages inline. The server remains the boundary.

## Things to know

- This draft's data holds the 19 checks but not the form versions of their forms, so I cannot confirm here that the existing checks' fields pass the new rule in your app. `verify-fix05.sql` will carry a clearly labelled read-only query for you to run before accepting, listing any existing check whose fields are missing or not numeric on the published version. Such checks are not changed and keep running; they would only be refused on Edit until their fields are corrected.
- Verification added: deactivate with no reason, 9 characters and spaces only refused; 10 characters accepted and found in the audit record; activate without reason accepted; unknown field, text field, field only on a draft version, field only on a scheduled version, and form with no published version each refused with the field named.
