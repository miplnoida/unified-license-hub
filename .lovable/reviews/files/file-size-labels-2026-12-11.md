# Uploaded-file size labels — 2026-12-11

## Rule
Files of at least 1 MB must display in MB with two decimals; smaller files retain KB (or bytes below 1 KB). Conversion uses 1024 bytes per KB and 1024 KB per MB, matching the supplied examples. This changes labels only, not files, metadata, permissions, upload limits or settled records.

## Code-read coverage
Every row below was read in this turn. Browser coverage is identified separately; code review is not a signed-in journey.

| Place | Previous behavior | Current behavior |
| --- | --- | --- |
| New Application Documents / batch upload (`BatchDocumentUpload`) | Always KB | Shared formatter |
| Add Document queue (`DocumentUpload`) | MB with one decimal | Shared formatter |
| Supporting Documents and draft review (`AttachmentList`) | MB with one decimal | Shared formatter |
| Single/multiple file fields, editable and read-only (`FormRenderer`) | Always KB | Shared formatter |
| Applicant/staff application documents (`ApplicationDocumentsPanel`) | MB with one decimal | Shared formatter |
| Application RFI attachment rows | MB with one decimal | Shared formatter |
| Application spreadsheet/XML upload panel | Always KB | Shared formatter |
| Registration supporting documents (`DocumentsStep`) | MB with one decimal | Shared formatter |
| Registration/submitted answer attachments (`AttachmentDisplay`) | MB with one decimal | Shared formatter; browser checked |
| Payment supporting evidence (`PaymentAttachments`) | MB with one decimal | Shared formatter |
| Legacy document list (`DocumentList`) | MB with one decimal | Shared formatter |
| Document Store | MB with one decimal | Shared formatter |
| Versioned document upload queue | MB with one decimal | Shared formatter |
| Document version history dialog | MB with one decimal | Shared formatter |
| Document Register | Uses `formatDocumentSize` | Wrapper delegates to shared formatter |
| Document Detail overview and previous versions | Uses `formatDocumentSize` | Wrapper delegates to shared formatter |
| Entity Documents | Uses `formatDocumentSize` | Wrapper delegates to shared formatter |
| Complaint upload field | MB with one decimal | Shared formatter; browser checked |
| Public complaint intake supporting-document rows (`StepsNarrative`) | Rounded integer MB/KB through `formatBytes` | Wrapper delegates to shared formatter |
| Complaint acknowledgement, including print labels | MB with one decimal | Shared formatter |
| Complaint detail attachment rows | MB with one decimal | Shared formatter |
| Complaint list detail attachments | MB with one decimal | Shared formatter |
| Complaint RFI attachments | MB with one decimal | Shared formatter |
| Correspondence attachment panel | Always KB; metadata is in KB | Convert KB to bytes for display, then shared formatter |
| Correspondence legacy version history | Always KB; metadata is in KB | Convert KB to bytes for display, then shared formatter |
| Conduct evidence upload queue | Always KB | Shared formatter |
| Interview upload queue and saved exhibit list | Always KB | Shared formatter |
| Technical Support upload queue | Always KB | Shared formatter |
| Certificate Signatory image-size refusal | Already two-decimal MB for oversized images | Shared formatter; limit unchanged |
| Workflow signature upload refusal | Already two-decimal MB for files over 2 MB | Already follows rule; unchanged |
| Workflow step signature limit | Displays a 512 KB limit, not actual file size | Unchanged |
| Legacy Upload Returns example rows | Prewritten MB sample strings, not real file metadata | Example data left unchanged |
| Correspondence upload command (`uploadCorrespondenceFile`) | Persists rounded KB via `add_correspondence_attachment` | Unchanged; presentation converts its existing KB value |
| Public complaint intake server processing | Validates byte limit and stores actual `file_size` bytes | Unchanged; no actual-size KB label |

Repository search of server functions/migrations found byte-based storage/validation and configured-limit messages, not another user-facing actual-size KB conversion. No background jobs or database functions were modified; this is not certification of their runtime behavior. Screens without a size label were not given new labels.

## Verification
- 121 tests passed across 11 files, including six exact-value formatter tests (5371.1 KB → 5.25 MB; 4785.2 KB → 4.67 MB; exactly 1 MB → 1.00 MB; below boundary; small/empty files; absent/invalid metadata).
- Existing form removal, supporting upload duplicate/replacement/removal, access-checked download, registration, versioning and public complaint rules passed.
- Browser rendered real `ComplaintAttachmentsField` and `AttachmentDisplay` controls at 1206×674 and 390×844, displaying 5.25 MB, 4.67 MB, 1.00 MB and 500.0 KB; no runtime errors. Screenshots reviewed under `/tmp/browser/file-sizes/`.
- Latest preview build was OK; diff whitespace check passed.
- No signed-in applicant/staff journey was performed; no stored record was written, replaced or deleted.