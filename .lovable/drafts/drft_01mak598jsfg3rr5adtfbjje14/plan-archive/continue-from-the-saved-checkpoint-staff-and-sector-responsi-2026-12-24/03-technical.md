## Technical details

- Outdated tests: `src/test/batch1FoundationGuards.test.tsx` (4 of 13). Current behaviour comes from `a53175206` and is covered by `src/test/config/sectorMasterData.test.tsx`.
- Possible defect: `staff_sector_responsibilities_change` raises when `sectors.regulator_id` is null. `staff_responsibility_removal_preview` reads the same column. Any fix is a new forward-only migration after `0330`, resolves the regulator from the officer's own authorised scope only when exactly one applies, and never writes `sectors.regulator_id`.
- Safeguard test joins `supabase/tests/regulatory/staff_sector_responsibilities.sql` and runs in a rolled-back transaction. `applications.license_type` is required.
- Background checks: `supabase/functions/_shared/authz.ts`, `add-application-remark`, `preview-decision-documents`.
- Practice staff and prerequisites: `db/snapshots/09-staff-sector-journeys.sql`, never replayed automatically.
- Evidence and rollback scripts: `.lovable/reviews/staff-sectors/`. The certification workbook is updated as a new version, with historical results unchanged.
