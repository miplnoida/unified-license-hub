# Upload format rule — 2026-12-14

## Rule (one shared source: `src/lib/uploadRules.ts`)

| Field type | Allowed |
|---|---|
| Image only | .png .jpg .jpeg |
| Document only | .doc .docx .xls .xlsx .pdf |
| Both / unspecified | all eight |

Each file must pass three checks before it is sent: extension, the type the browser reports, and the file's opening bytes (a renamed file is refused). Uppercase extensions are accepted. Size limits, mandatory rules, duplicate/replace rules, permissions and form versioning are unchanged. Files already stored are untouched and still open under the existing preview/download rule.

Designer-configured fields (Form Management and Registration forms) keep the designer's narrower list; entries that are no longer accepted (CSV, ZIP, RAR, TXT, WebP) drop out, and a field left with nothing accepts all eight. This applies to existing form versions as well as new ones, with no stored form changed.

**Owner decision 2026-12-14: screen checks only.** No server, storage or database change was made. A request that bypasses the screens can still store another format.

## Testing locations (41 upload fields updated)

Status: **Passed (test)** = automated test of the real component; **Passed (control)** = shared control exercised in a browser with real files; **Untested** = code updated, not exercised signed-in.

| # | Module | Menu navigation / URL | Form | Upload field | Allowed | Role | Status |
|---|---|---|---|---|---|---|---|
| 1 | Licensing | Applications → New Application → form steps (`/applications/new`, `/applications/:id/forms`) | Any form built in Form Management (incl. Credit Union forms) | Any single file question | Designer's list, else all 8 | Applicant | Untested |
| 2 | Licensing | same | same | Any multi-file question | same | Applicant | Untested |
| 3 | Licensing | same | same | File column inside a table question | same | Applicant | Untested |
| 4 | Post-licence | Post-Licence → New request (`/post-license/new`, `/post-licensee/applications/:id/forms`) | Post-licence service forms | Same three field kinds as 1–3 | same | Licensee | Untested |
| 5 | Admin | Forms → Form Builder → Preview | Any form | File questions in preview | same | Admin | Untested |
| 6 | Licensing | New Application → Documents step; Application detail → Documents | Supporting documents | Add Document | all 8 | Applicant / officer | Passed (test) |
| 7 | Licensing | same | Supporting documents | Batch document upload | all 8 | Applicant / officer | Passed (test) |
| 8 | Licensing | Application detail → Documents → Replace | Supporting documents | Replace | all 8 | Owner of the file | Passed (test + control) |
| 9 | Licensing | Application detail → Information requests | RFI response | Response document | all 8 | Applicant | Untested |
| 10 | Registration | `/register/applicant`, `/register/entity`, `/registration/update/:id` | Registration steps | File questions | Designer's list, else all 8 | Public / pre-licensee | Untested |
| 11 | Registration | same | Registration steps | Signature image | PNG JPG JPEG | Public / pre-licensee | Untested |
| 12 | Registration | same → Documents step | Supporting Documents | File (per document type, incl. Replace) | Designer's list, else all 8 | Public / pre-licensee | Passed (test) |
| 13 | Payments | Application → Payment step → Record offline payment | Offline payment | Proof of payment | all 8 | Applicant | Passed (test) |
| 14 | Payments | Payments → payment (`/payments/:id`) | Payment record | Supporting Documents → Upload Proof | all 8 | Applicant / Finance | Untested |
| 15 | Documents | Documents (`/documents`) → Add document | Add document | File | all 8 | Staff with upload permission | Untested |
| 16 | Documents | Document Store (`/documents/legacy-store`) → Replace | — | Replacement file | all 8 | Staff | Untested |
| 17 | Documents | Document detail → Upload new version | Versioned upload | Files | all 8 | Staff | Passed (test, transport) |
| 18 | Complaints | Complaints → New (`/complaints/new`, `/complaints/internal/new`) | Complaint | Attachments | all 8 | Complainant / staff | Untested |
| 19 | Complaints | Public complaint form (`/submit-complaint`, `/complaints/submit`) | Public complaint | Supporting documents | all 8 | Public | Passed (test, format check) |
| 20 | Complaints | My complaint information requests (`/entity/complaint-rfis`) | RFI response | Supporting documents (2 variants) | all 8 | Institution user | Untested |
| 21 | Correspondence | Correspondence → thread → Attachments (`/correspondence/thread/:id`) | Thread | Attachments | all 8 | Staff / institution | Untested |
| 22 | Correspondence | thread → reply box | Message | Attach files | all 8 | Staff / institution | Untested |
| 23 | Correspondence | Correspondence → New | Intake | Attachments | all 8 | Staff / institution | Untested |
| 24 | Support | Support (`/support`) → New ticket | Ticket | Attachments | all 8 | Any signed-in user | Untested |
| 25 | Fit & Proper | F&P → Screening (`/fpa/screening`) → finding | Finding | Upload evidence | all 8 | F&P officer | Untested |
| 26 | Fit & Proper | F&P → Conditions (`/fpa/conditions`) | Condition | Evidence file | all 8 | Institution / officer | Untested |
| 27 | Fit & Proper | F&P → Manual tasks → task (`/fpa/manual-tasks/:id`) | Finding evidence | Browse **and** drag-and-drop | all 8 | F&P officer | Untested |
| 28 | Returns | Returns → filing (`/entity/returns/filings/:id`) → Evidence | Filing | Upload evidence | all 8 | Institution | Untested |
| 29 | Supervision | My supervisory actions (`/entity/supervisory-actions`) | Action response | Evidence | all 8 | Institution | Untested |
| 30 | Institution | My Institution → Access requests | Access request | Authorisation letter | all 8 | Primary User | Untested |
| 31 | Institution | same | Access request | Supporting documents | all 8 | Primary User | Untested |
| 32 | Conduct | Conduct → Investigations → Evidence | Evidence | File | all 8 | Conduct officer | Untested |
| 33 | Conduct | Conduct → Investigations → Interview → Attachments | Interview record | File | all 8 | Conduct officer | Untested |
| 34 | Account | Profile (`/profile`) | Profile | Change Photo | PNG JPG JPEG | Any signed-in user | Untested |
| 35 | Admin | Users (`/admin/users`) → Create user | User | Photo | PNG JPG JPEG | Admin | Untested |
| 36 | Admin | Users → Edit profile | User | Change Photo | PNG JPG JPEG | Admin | Untested |
| 37 | Settings | Branding (`/settings/branding`) | Branding | Primary Logo | PNG JPG JPEG | Admin | Untested |
| 38 | Settings | Branding | Branding | Favicon | PNG JPG JPEG | Admin | Untested |
| 39 | Settings | Certificate signatory (`/settings/certificate-signatory`) | Signatory | Signature image, Seal image | PNG JPG JPEG | Admin | Untested |
| 40 | Workflows | Approval Workflows → step → actions | Step action | Signature image | PNG JPG JPEG | Admin | Untested |
| 41 | Licensing | Application → workflow action dialog | Decision | Upload digital signature | PNG JPG JPEG | Officer | Untested |

Form designers: Form Builder "Allowed File Types" no longer offers CSV or Archive; Registration form field editor no longer offers Text or Zip.

## Deliberately unchanged (data imports, not document uploads)

Master data import (.xlsx/.xls), Form import from Excel/Word, Bulk intake CSV (applications, complaints), SLA holiday CSV, Returns and Application data upload (.xlsx/.xml). These read the file's contents into records and need their own formats.

## Checks run

- `uploadRules.test.ts` (19) and `uploadRuleNote.test.tsx` (1): every row of the requested scenario table, uppercase, misleading extension, designer lists, inline message.
- Updated to the new rule: `documentVersioning`, `documentReplacement`, `offlinePaymentDialog`, `registrationSupportingDocuments`, `supportingDocumentDuplicates`, public-intake `logic` — 115 tests pass across these 8 files.
- Wider upload/document/registration/payment set: 1645 pass; 9 fail in three files this change did not touch (`batch1FormBuilderAuth`, `batch1FoundationGuards`, `csvSafe`).
- Browser (`/tmp/browser/upload-rule/check.py`, real PNG/JPG/PDF/DOC/XLS/DOCX/XLSX/ZIP/EXE/MP4/GIF and two renamed files): picker `accept`, hint text, the three messages inline, browse and drag-and-drop, mixed selection keeps only valid files, invalid replacement keeps the original and shows no confirmation, valid replacement proceeds.

## Not verified

- No signed-in journey on any screen; every "Untested" row above.
- "Save and reopen a draft keeps uploaded files": not exercised; the draft save path was not changed.
- Server-side refusal: not built (owner decision).

## Known side effects

- Fields that previously accepted WebP, TXT or CSV (documents, complaints, payment proof, signatures) and SVG/ICO (workflow signature, favicon) no longer do.
- Public complaint form shows its refusal in the form's notice area rather than directly under the field.
- Registration "Supporting Documents" with no configured list now accepts Word and Excel as well as PDF and images.
