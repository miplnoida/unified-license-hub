# src/lib

- Institution Web Users tab: `loadEntityWebUsers`/`webUserCreateOffer`; failed read ≠ empty list.
- Correspondence drafts show only to their author (`readableMessages`/`ownDrafts`).
- Stored rich text shown to another user renders only through `sanitizeMessageHtml` (allow-list); regex filtering is never the boundary.
- Applicant editability: `isApplicantEditable` mirrors the server rule; licensing prerequisites shown to staff come only from `application_licensing_readiness_view` (`licensingReadiness.ts`).
