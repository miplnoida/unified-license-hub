# Registration submission direct Download

## Rule
Download must save the document directly, not open a print page or new tab. Explicit Print / Save as PDF actions remain Print actions. Existing submitted/paid/sent records and permissions stay unchanged.

## Read-code inventory
- RegistrationSuccess and the successful PreLicenseeRegistration navigation: displayed receipt uses shared SubmissionAcknowledgement, which previously called window.print when no custom download handler existed. It now generates a PDF copy of the displayed title, message, reference, submission date/time, status and next step, and saves through saveBlobAs.
- SubmissionAcknowledgement shared component: only active usage found is RegistrationSuccess. Custom stored-document handler remains supported. No submit or account commands added.
- SubmissionAcknowledgementPanel in ApplicationDetail: applicant, internal and artifact variants share useDownloadAcknowledgement. That hook previously opened an authorized PDF in a new tab despite Download labels. It now saves exactly the existing access-checked bytes; combined View / Download labels changed to Download. Stored artifacts are never regenerated or rewritten by this change.
- application-acknowledgement download_url handler: existing deliver=file branch returns authorized stored bytes through fileResponse. Unchanged; caller rights still enforced there.
- RegistrationStepRenderer / AttachmentDisplay: uploaded files already use FileReviewActions and the access-checked saveBlobAs path. No change needed.
- ComplaintAcknowledgement: explicitly named Print / Save as PDF uses a print window; intentional and unchanged.
- Shared saveBlobAs: already uses an octet-stream download under the true filename, delayed URL revocation and no new tab. Reused unchanged.
- No background job or database command creates this new local receipt copy. Existing official acknowledgement generation/delivery jobs remain unchanged; their stored output is downloaded rather than regenerated.

## Verification
- Actual /registration/success browser page at 1280x1800 and 390x844: Download emitted a PDF with the reference-based filename, no new tab, no print call, no navigation and no page errors.
- Browser history held synthetic displayed receipt values only; no actual registration, account, email or database record created or changed.
- Downloaded PDF inspected with pypdf and pdftoppm: one page, correct reference/date/status/next-step text; rendered image inspected with no overlaps, clipping or missing text found.
- 11 tests passed across receipt download, authorized stored acknowledgement download/refusal, saveBlobAs and accessCheckedDownloads. Long content pagination also covered.
- Preview build OK after fixing test locator typing.
- Full registration submission journey and signed-in stored acknowledgement button not exercised; the successful receipt Download itself exercised in the real page. Nothing published.
