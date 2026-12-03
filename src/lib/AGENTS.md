# src/lib

- Institution Web Users tab: `loadEntityWebUsers`/`webUserCreateOffer`; failed read ≠ empty list.
- Correspondence drafts show only to their author (`readableMessages`/`ownDrafts`).
- Stored rich text shown to another user renders only through `sanitizeMessageHtml` (allow-list); regex filtering is never the boundary.
