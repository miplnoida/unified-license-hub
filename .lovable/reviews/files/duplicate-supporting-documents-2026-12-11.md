# Duplicate supporting documents

## Rule
An applicant should not accidentally add another supporting document with the same filename as a document already available in that application's list or upload queue. Updates use the existing Replace action.

## Implemented
- One filename check (`supportingDocumentDuplicates.ts`) used by both Add Document and Batch document upload, at selection and immediately before upload.
- Filename matching ignores case and surrounding whitespace and normalizes Unicode. It does not claim byte-level/content identity: a renamed file can still be uploaded. Changed content with the same filename uses Replace.
- Reads existing caller-scoped legacy documents, secure uploads, application form-field uploads and current versioned documents. No file downloads, permission changes or database changes for duplicate checking.
- Duplicate selections do not enter the queue. Mixed selections retain unique files. Read failures stop upload and show an accessible alert.
- Successful files leave the queue even when a later upload fails; failed files remain for retry. Existing stored documents are never cleaned up or deduplicated.

## Places checked by reading code
| Place | Result |
| --- | --- |
| New Application Documents step, including resumed drafts (`NewApplication.tsx`) | Both shared upload controls receive application scope and now use the rule. |
| Application Detail editable Supporting Documents (`ApplicationDetail.tsx`) | Same two controls, so same rule; existing owner/view/workflow gates unchanged. |
| New Application Review list | Display only; no additional upload path. |
| Application Forms and Post-Licence Application Forms uploaded-document summaries | AttachmentList displays attachments and offers intentional replacement when permitted; question-field uploads are separate working answers, not another supporting queue. |
| AttachmentList, DocumentList, ApplicationDocumentsPanel / useApplicationDocuments | Read-only listing/preview paths; consolidated list includes form-field/current-version sources, now included in duplicate checks. Existing answers and history left intact. |
| ReplaceFileButton / replaceSupportingDocument | Intentional replacement is separate from Add; duplicate guard deliberately does not block replacement. |
| Document Store | Browse, review, remove and replace only; no Add/batch queue. Unchanged. |
| uploadFormFile | Saves a question answer; the same file may legitimately answer separate questions. Unchanged; its existing application files are recognized by the supporting queue. |
| secureUpload and Batch upload transport | No filename uniqueness server constraint is introduced. Shared screen checks precede their existing storage/row writes; validation and pending-scan behavior remain intact. |
| DMS uploadNewDocument/uploadNewVersion (`dmsIngest.ts`) | Separate governed document/version workflow, not an applicant Supporting Documents queue. Intentional NEW_VERSION remains unchanged. |
| file_uploads_scan_status_guard migration and file_upload_enqueue_scan regression contract | Scan-release guard/scan-job contract is separate from applicant filename selection. Source/contract read, not run against the shared database; no scan/scheduler changes. |

## Verification
- 67 tests passed in four files, including 24 duplicate-rule cases: legacy/secure rows, missing MIME metadata, case/whitespace, form-field/current-version sources, other application scope, mixed selection, queue repeats, upload-time recheck, read refusal, normal upload and partial-failure retries. Replacement/removal/file-action regressions retained.
- Browser against the running preview, real BatchDocumentUpload and DocumentUpload, with mocked metadata/storage requests only: existing PDF and DOCX rejected before staging, unique PDF accepted, queued uppercase duplicate rejected, unique batch upload completed through mocked storage/record writes. No runtime errors. Desktop and mobile warnings inspected; warnings use role=alert and upload controls/metadata fields have accessible names.
- Latest preview build OK after resolving a heterogeneous-query TypeScript inference issue.
- Live requested application redirects to Sign In. Signed-in upload/reload/review with an approved existing synthetic applicant was not verified; no genuine or settled records changed. No certification PASS asserted.

Temporary browser evidence: `/tmp/browser/duplicate-documents/`; these are component/network-simulation checks, not signed-in application evidence.

## Limits
This is a filename-based screen warning/block, not a database uniqueness constraint. A simultaneous upload in another tab after the final read can still race; no server change was authorized or made.