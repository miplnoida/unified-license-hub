# src/components/auth

- Portal pages staff also open (Applications, Payments) pass `staffModules` to `PortalRoute` — so staff outside the remit get the access notice.

- `ApplicationEditGate` reads caller-scoped action state before mounting applicant edit pages (continue, initial/post-licence forms, new URLs with a draft); missing state refuses editing, and staff retain their existing gates — so a direct URL cannot bypass lifecycle restrictions.
