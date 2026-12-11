# Same-name replacement warning

## Rule
Selecting a replacement with the original document's filename must warn and stop before upload. Comparison uses the existing trimmed, Unicode-normalized, case-insensitive filename key. Different-name replacement retains its normal confirmation and permissions.

## Code-read coverage
- New Application Documents and draft review: both use AttachmentList → ReplaceFileButton; covered by the shared guard.
- Application Forms and Post-Licence Forms: use the same list with existing owning-applicant/workflow editability; covered by the shared guard.
- AttachmentList: supplies the original saved filename and retains existing upload-first replacement transport and scoped detachment.
- Registration DocumentsStep: separately implemented replacement; now checks the shared guard before validation/upload.
- Document Store: separately implemented replacement; now checks the shared guard before calling replaceSecureUpload.
- replaceSupportingDocument and replaceSecureUpload: inspected; no transport, storage, permission or history changes made. They are called only after these screen guards.
- Supporting-document Add/Batch Upload: existing duplicate checks remain unchanged. Version uploads are not replacement of the selected supporting-document row and remain unchanged.
- No background job or database command was introduced or changed for this screen-only warning; scan processing stays unchanged.

## Verification
- 61 tests passed across replacement, removal, duplicate supporting uploads and registration documents/downloads.
- Browser exercised the actual ReplaceFileButton: same filename and uppercase variant warn without invoking replacement; original stays; a different filename still supports Cancel and confirmed replacement once; no runtime errors. Warning screenshot reviewed.
- Latest preview build: OK.
- Actual application URL redirected to Sign In. Signed-in application, registration and Document Store replacement/reload remain unverified; no genuine records were changed.