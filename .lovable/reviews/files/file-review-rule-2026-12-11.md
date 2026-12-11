# One file-review rule across OLRAS — 2026-12-11

## Rule (single source: `src/lib/fileReview.ts`, shown by `src/components/shared/FileReviewActions.tsx`)
| File type | Actions | Experience |
|---|---|---|
| Word / Excel (.doc .docx .docm .dot* .xls .xlsx .xlsm .xlsb .xlt*) | Download only | No preview icon; note "Download to review this file."; clicking the name downloads the original |
| PDF, PNG, JPG/JPEG, WEBP, GIF, TXT, CSV | Preview and Download | Name and eye icon open an in-page preview (with its own Download); Download saves the original bytes under the original name |
| Anything else (HTML, SVG, archives, unknown) | Download only, no note | Never rendered in the site (existing security rule kept) |

Type is decided by the file name's extension (any case), then the storage path, then the saved type — so uppercase extensions and older uploads without type metadata follow the same rule. Access is unchanged: each screen still loads the file with its own access-checked call on every click.

## Screens changed (all use the shared control)
Application form upload fields (single and multiple; drafts, edit, corrections, all form versions); read-only submitted answers / registration review rows (`AttachmentDisplay`); All Application Documents (applicant and staff); application RFI attachments; payment evidence (`PaymentAttachments`); shared `AttachmentList`; `DocumentList`; versioned documents list and version history; Document Store; registration Supporting Documents step; return filing evidence; complaint detail, complaints list dialog, complaint acknowledgement, complaint RFI attachments; correspondence thread attachments; support tickets (requester and staff queue); Fit & Proper screening evidence, manual task evidence, condition evidence; conduct evidence repository and interview documents; portal-user access request letters (institution and staff).

Not changed (not uploaded attachments): generated certificates/acknowledgements/decision documents, avatars, signatory and signature images, external web links.

## Verified
- Unit/component tests: 220 run, 213 pass; the 7 failures are all in `batch1FormBuilderAuth.test.tsx` (a mock missing `useFormVersions`, Form Builder page — not touched here).
  New: `src/lib/fileReview.test.ts` (22), `src/test/fileReviewActions.test.tsx` (15); updated `formDocumentAccess`, `attachmentDownload`, `registrationDocumentDownload`.
- Real browser (Chromium, running app, real files; script `file-review-2026-12-11-check.py`, screenshots alongside): the shared control with no type metadata and the read-only submitted-answers rows, 14 files each:
  - .DOCX .doc .docm .xlsx .xls .xlsm .XLSB — no preview button, note shown, name click and Download icon each saved a byte-identical file under the original name.
  - .PDF (page rendered), .JPG .png .webp .gif (image displayed), .txt .CSV (text shown) — preview from icon and from name; Download from the row and from the preview saved byte-identical files.
- Read-only data check: stored uploads today are pdf 96, png 44, xlsx 14, docx 9, jpg 3, jpeg 2; none lack a type.

## Not verified
- Signed-in journey (upload → draft → submit → staff review) and opening an older submission on the live screens: needs approved QA applicant and staff sessions; it also writes test files and a submission to the shared database.
- Each individual screen listed above was not opened signed-in; they share the one control that was exercised.
- No stored file with .docm/.xlsm/.xlsb/.txt/.csv/.webp/.gif exists yet, so those types were checked with sample files only.
