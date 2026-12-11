# Confirmed document removal — 2026-12-11

## Changes
- The screenshot's New Application supporting-document upload step and its draft review list now opt into Remove, alongside the existing file review actions.
- Application Forms and Post-Licence Application Forms opt in only for the owning applicant on an editable, non-review application.
- Standalone list removal targets exactly the caller's uploaded row within the current application. Errors or zero affected rows retain the displayed attachment and show an error. Existing row policies remain the write boundary.
- Form-field attachments shown in aggregate lists remain read-only: removal belongs in their actual form field, to avoid leaving a saved answer pointing to a removed upload.
- Single, multiple and table form uploads; registration supporting documents and file fields; own editable payment proof; Add Document queues and batch queues share `RemoveFileButton` and the SweetAlert confirmation. Document Store's existing Delete action now confirms as well.
- Cancel performs no removal. Repeated clicks are suppressed only on Remove; existing Preview/Download behavior is unchanged.
- Working form removal clears the working answer; explicit Save retains its existing semantics. Stored bytes and historical versions are not deleted by these working-answer controls. Standalone/payment controls detach the exact row and preserve underlying bytes rather than risking another saved reference.
- No schema, permission, backend or shared business-record changes were made during verification.

## Checks
- 60 tests passed in nine files: documentRemoval, formFileRemoval, formRowDeleteConfirmation, fileReviewActions, attachmentDownload, formDocumentAccess, registrationSupportingDocuments, registrationRequiredDocuments, registrationDocumentDownload.
- Includes legacy and secure standalone lists, uploader scope, read-only refusal, form-field aggregate protection, server error/zero-row responses, payment scope, registration callback, single/multiple/table answer removal, preservation of other files/table values and stored versions.
- Browser checks used real app components with locally supplied sample data, not an authenticated application journey: Office download preserved; confirmation precedes removal; Cancel keeps the file; confirm removes exactly once; staged PDF upload follows the same flow; desktop 1206×674 and mobile 390×844 alerts checked; no runtime errors.
- Screenshot/script evidence is under `/tmp/browser/document-removal/` (temporary).
- Latest preview build reports OK.

## Not verified
The requested application URL redirects to Sign In. No approved existing synthetic applicant session was available for a signed-in remove → refresh → review journey. Real records were not deleted or detached. Per-screen authenticated verification remains open; the tests and browser component checks do not certify those journeys.