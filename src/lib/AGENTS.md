# src/lib

- Institution Web Users tab: `loadEntityWebUsers`/`webUserCreateOffer`; failed read ≠ empty list.
- Correspondence drafts show only to their author (`readableMessages`/`ownDrafts`).
- Stored rich text shown to another user renders only through `sanitizeMessageHtml` (allow-list); regex filtering is never the boundary.
- Applicant editability: `isApplicantEditable` mirrors the server rule; licensing prerequisites shown to staff come only from `application_licensing_readiness_view` (`licensingReadiness.ts`).
- Per-form diagnosis and missing mandatory items shown on any screen come only from the server (`application_licensing_readiness_view` for staff, `application_requirements_status_view` for the applicant); the browser labels them and never derives its own list - so regulator and applicant always read the same reason.
- The form's show/hide/require rules live only in `formFieldRules.ts`; a rule change must also change the server routine `form_missing_required_items` and the shared samples in `src/test/fixtures/formMissingItemsParity.json` - so the server never lists an item the form would not ask for.
- Read-only form answers on Application Detail come from `submittedFormAnswers.ts`: the working copy wins, and an empty one is filled only from the server routine `application_submitted_form_answers`; the browser never reads other users' `form_responses` - so a damaged working copy can never show a blank submission, for any staff role.
- Stored files open only through `accessCheckedFile.ts` (an authenticated fetch on every open; types a browser could run are forced to download); never `createSignedUrl` - so a revoked permission stops downloads at once and an upload can never run as site content.
- Another person's name for a record label comes only from `profileNames.ts` (server routine `profile_names`: id, name, email) - so name visibility is decided, and later tightened, in one place.
- One-time-link password setting follows `passwordLinkOutcome.ts`: the direct password route is used only when the server reports no profile, never after a failed call - so a password is never changed while the "must change password" requirement stays set.
- A session whose account is deactivated is ended on screen by `accountActiveGate.ts` (checked in `AuthContext` on every profile refresh); new sign-ins are refused by the sign-in block set in `toggle-user-status` - so deactivation does not wait for the sign-in token to expire.
- Sign rules for form answers (negative numbers, identifier text starting with a minus) live only in `numberSign.ts`; every renderer and the form builder toggle use it - so application, registration and table inputs never disagree.
- Registration character limits and post-code format come only from `registrationFieldLimits.ts` (a designer-set limit wins) - so the input cap and the Next-button check never disagree.
- Blank rows in a mandatory table are refused on Next by `tableAnswers.ts` (screen check only; the server mandatory-item list is unchanged) - so the rule has one place and is not mistaken for server enforcement.
