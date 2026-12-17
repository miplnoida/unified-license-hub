# Filing User could not start a return — 2026-12-17

Reported: Mr. Isha Chaudhaary (Filing User of Manjeet Ray, not the Primary User) saw "You can view Returns but do not have permission to prepare a new filing."

Read-only findings: the membership is approved, role Filing User, with prepare_filing and submit; the server rules (`returns_can_prepare`, `returns_open_filing`) allow it. The Returns screen built the user's rights by reading the role's capability rows, which only regulator staff may read (`sec_crit01_internal_read`), so every non-Primary institution user got an empty list. The Primary User was unaffected because that role is recognised by a flag.

Change (screen only, no database change): `useMyApprovedMemberships` now asks the existing server routine `wb_membership_capability` (signed-in user only) per capability via `src/lib/returns/membershipCapabilities.ts`. Test `src/test/membershipCapabilities.test.ts` (3 cases) passes; build OK.

Other places checked: no other screen reads the capability rows; Returns list, filing workspace and New Return all use this one source.

Not verified: the journey as that user in a browser.
