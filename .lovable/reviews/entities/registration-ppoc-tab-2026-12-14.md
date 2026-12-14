# Registration PPOC tab — 2026-12-14

## Scope and cause

The shared Web Users panel explicitly enriched portal accounts with active `ppoc_entity_mappings` and rendered a PPOC Mappings column. Those rows describe delegated access to additional institutions, not the Principal Point of Contact captured during applicant registration.

This change removes that mapping enrichment and column. It adds a read-only PPOC tab beside Web Users in Entity 360 and institution detail. The tab reads the existing permission-checked `get-licensee-registration` service and selects only first name, last name, email, telephone and registration reference. No password, confirmation, document, other form answer or delegated mapping is selected.

No server function, database object, registration, account, mapping, permission, role, notification or other business record was changed. Admin → PPOC Mappings and all unrelated holds remain unchanged.

## Access

- Web Users remains guarded by `user_management.view` and the existing account services.
- PPOC navigation and content are guarded by `registration_management.view`, matching `get-licensee-registration`.
- Direct links: `/entities/:entityId?section=ppoc` and `/admin/licensees/:id?tab=ppoc`.
- Unknown institution-detail tab values still open Background Info.

## Automated checks

Command: `bunx vitest run src/test/registrationPpoc.test.tsx src/test/entity360WebUsers.test.tsx src/test/primaryUserRequired.test.tsx --maxWorkers=2`

Result: 3 files, 38 tests, all passed.

Coverage includes:
- Canonical values Marcus / Felix / `marcus.felix@qa.olras.invalid` / `7584547712` / `REG-2026-000003`.
- Fallback for older rows, with canonical top-level values winning when both exist.
- Explicit field selection excludes password-like values.
- Missing registration is distinct from a failed read; retry loads the contact afterwards.
- PPOC selection and direct link in Entity 360.
- Without registration view access, PPOC entry/content are absent while Web Users remains available.
- Institution detail accepts `?tab=ppoc`; unknown values retain the default.

Command: `oj typecheck -b --noEmit`

Result: passed with no output. Preview build log: build OK. `git diff --check`: clean.

## Browser verification

Used the existing draft Super Administrator from the earlier institution checks. The fallback regulator administrator was tried first and received the existing Entity 360 Access Denied page; no permission or role was changed.

Real, unmocked reads for Vieux Fort Remittance Services Ltd (`71b56912-31a0-4c7f-b1fd-3e68167ad3df`):

| Check | Result |
|---|---|
| Entity 360 → Web Users | Pass: account list and actions remain; no PPOC Mappings column |
| Entity 360 → PPOC | Pass: Marcus, Felix, `marcus.felix@qa.olras.invalid`, `7584547712`, `REG-2026-000003` |
| Entity 360 direct `?section=ppoc` | Pass: PPOC selected and actual values shown |
| Institution detail direct `?tab=ppoc` | Pass: PPOC tab active and actual values shown |
| Institution detail → Web Users | Pass: no PPOC Mappings column |
| Browser page errors | None |

The no-registration and failed-read presentations were then checked by stubbing only the `get-licensee-registration` browser response. No other app request or source module was stubbed:
- `{ "registration": null }` showed the no-linked-registration state.
- `{ "error": "REGISTRATION_READ_UNAVAILABLE" }` showed the error and Try again control.

The actual registration journey and positive reads used no response stubs. No email was sent, no queue was dispatched, no payment or scheduler ran, and no publishing occurred.
