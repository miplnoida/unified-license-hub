# Shared controls

- Uploaded-file size labels use `formatFileSize` from `fileSize.ts`; convert legacy KB metadata to bytes only for display — so uploads, reviews and historical attachment lists share units without changing stored sizes or upload limits.

- Supporting-document queues use `supportingDocumentDuplicates.ts` before staging and upload, with caller-readable application/form/current-version filenames; intentional Replace stays separate — so repeated filenames warn consistently without blocking legitimate document updates or changing history.
- Supporting-document Replace, registration and Document Store use `refuseSameDocumentReplacement` before upload and pass their enabled picker opener to its synchronous confirmation callback — so matching filenames warn without changing the attachment and choosing another file retains browser user activation.