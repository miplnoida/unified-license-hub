# Implementation and verification

## Implementation

1. Add a reusable, read-only registration PPOC panel. It will call the existing `get-licensee-registration` service with the institution ID and name, then select only the stored registration contact fields. Top-level registration values are authoritative; the matching saved form values provide a fallback for older rows. Password-like fields are excluded explicitly.
2. In `WebUsersTab`, remove only the PPOC-mapping enrichment and column. Keep user search, Primary User status, create/edit/view, activation, password reset and deletion behavior unchanged.
3. Add **PPOC** navigation and lazy-loaded panel rendering to `Entity360Detail` and `LicenseeDetail`. Extend the existing linkable-tab allow-list for `ppoc`.
4. Gate the PPOC entry and panel with `registration_management.view`, matching the existing registration lookup service. Web Users remains gated by `user_management.view`; one permission will not substitute for the other.
5. Leave `ManageWebUsers`, `PpocManagement`, all server functions and all database records unchanged.

## Tests

- Add focused data-selection tests using concrete registration values: Marcus / Felix / `marcus.felix@qa.olras.invalid` / `7584547712`; verify fallback values, missing registration, read failure and exclusion of password fields.
- Extend Entity 360 navigation tests for PPOC selection, direct links and permission refusal; add institution-detail link parsing coverage for `?tab=ppoc`.
- Run the related test files and the full TypeScript check.

## Browser verification

- Open Entity 360 for Vieux Fort Remittance Services Ltd and confirm Web Users no longer shows PPOC Mappings.
- Open **PPOC** and confirm the four registration values above and source `REG-2026-000003`.
- Confirm the institution-detail PPOC tab and both direct links.
- Check no-registration and failed-read states without changing business records.
- Check browser errors and the build log before reporting completion.
