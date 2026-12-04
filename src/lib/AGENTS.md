# src/lib

- Institution Web Users tab: `loadEntityWebUsers`/`webUserCreateOffer`; failed read ≠ empty list.
- Correspondence drafts show only to their author (`readableMessages`/`ownDrafts`).
- Stored rich text shown to another user renders only through `sanitizeMessageHtml` (allow-list); regex filtering is never the boundary.
- Applicant editability: `isApplicantEditable` mirrors the server rule; licensing prerequisites shown to staff come only from `application_licensing_readiness_view` (`licensingReadiness.ts`).
- Per-form diagnosis and missing mandatory items shown on any screen come only from the server (`application_licensing_readiness_view` for staff, `application_requirements_status_view` for the applicant); the browser labels them and never derives its own list - so regulator and applicant always read the same reason.
- The form's show/hide/require rules live only in `formFieldRules.ts`; a rule change must also change the server routine `form_missing_required_items` and the shared samples in `src/test/fixtures/formMissingItemsParity.json` - so the server never lists an item the form would not ask for.
