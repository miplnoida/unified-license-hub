# Published policy content in registration and submission; CKEditor 5 (2026-12-15)

## Root cause
Published content was reachable only as links to the public pages (opened in a new tab). Registration relied on two configured declarations ("I agree to the terms & conditions", "I agree to the privacy policy") whose stored address is an external site; application Review & Submit never referred to either document. No screen displayed the published text in place.

## Changed
- `src/lib/policyConsent.ts`, `src/components/content/PolicyConsent.tsx`, `PolicyDialog.tsx` (shared consent + popup; reads `content_page_public`, refetched on open, no caching).
- `ReviewAcknowledgement.tsx` (`policyConsent`), `ApplicationReviewBuilder.tsx` (default `application`): New Application, Application Forms, Post-Licence Forms, Application Detail review.
- `PreLicenseeRegistration.tsx`, `DeclarationsStep.tsx`: consent above the final button; Terms/Privacy-only declarations not asked twice.
- CKEditor 5 (`ckeditor5` 49.3.0, `@ckeditor/ckeditor5-react` 12): `PolicyCkEditor.tsx`, switch in `PolicyRichTextEditor.tsx`, key in `src/lib/ckeditorLicense.ts` (empty: built-in editor `PolicyBasicEditor.tsx` stays). `sanitizePolicyHtml.ts` allows font, colour and table styling only.
- No database, server function or stored record changed.

## Results
| Scenario | Status |
|---|---|
| Open Terms & Conditions / Privacy Policy during registration: latest published Version 1, date, content, Close (1280 and 390 wide) | Passed (browser, live published content, relaxed registration config in the browser only, nothing submitted) |
| Close popup: box stays unticked, form kept | Passed (browser) |
| Proceed without consent: blocked with inline message | Passed (browser + test) |
| Proceed with consent calls submit | Passed (component test); real registration not submitted |
| Application Review & Submit without / with consent | Passed (component test); signed-in journey Untested |
| Document not published: consent and submit blocked with message | Passed (test) |
| Republished version withdraws an earlier tick | Rule tested; live republish Untested |
| Save draft without consent | Unchanged code path; Untested in browser |
| CKEditor toolbar (18 tools), stored h2/table content loads, preview matches | Passed in a development-only run with mocked responses; not active until the licence key is set |
| Save draft / publish / version history | Existing tests passed (editor mocked); live Untested |
| Consent recorded; backend rejects submission without consent; older submissions keep consent versions | Not built: database change not approved |
