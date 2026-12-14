# Sector, sub-sector and category master data

## Confirmed scope
- Treat new sectors as master data without regulator association for now.
- Remove the Regulator dropdown from sector creation and editing, and remove only the Regulator column from the sector list.
- Keep the Sector column on sub-sector lists and both Sector and Sub-Sector columns on category lists. Keep their required parent selections during creation and editing.
- Preserve existing records, regulator links, permissions and unrelated workflows. Do not publish.

## What was checked
- Master Configuration currently shows a regulator dropdown, requires a regulator for new sectors, and includes a Regulator list column.
- Sector creation and Excel imports currently send regulator ownership; the sector update helper also sends null when ownership is omitted, so removing the dropdown alone could erase an older association.
- Sector, sub-sector and category lists currently pass the Working Regulator into their read hooks, which filter by regulator. This would hide newly unassigned master data whenever a regulator is selected.
- Lovable Cloud permits a null sector regulator: the column is nullable with no default, and the sector table has no custom triggers or constraint requiring association. The existing governed save command accepts supplied mutable columns and enforces permission checks and audit logging.

## Implementation order
1. Remove the sector regulator dropdown, its required-field validation and the Regulator list column. Remove now-unused regulator-option loading from this screen.
2. Make new sector creation and sector Excel import explicitly save no regulator association, regardless of the Working Regulator selection.
3. Make ordinary sector edits update only name/status and preserve an existing regulator association. Keep explicit regulator-assignment tools unchanged.
4. Stop applying Working Regulator filters to the sector, sub-sector and category reads on Master Configuration so authorized unassigned records and their descendants remain visible. Keep caller access checks, loading/error states, duplicate checks and parent-selection rules unchanged. Do not alter shared hook behavior for other screens.
5. Preserve the previously approved Working Regulator banner and service behavior. Add a brief clarification on the three affected tabs that these master lists are independent of that selection.
6. Verify sector add/edit/import, sub-sector and category add/edit, parent columns, duplicate prevention and permission refusals. Update project architecture guidance for this narrow master-data exception.

## Technical details
- Main changes: `src/pages/admin/MasterConfiguration.tsx` and the sector payload handling in `src/hooks/useMasterConfig.ts`.
- Distinguish an omitted regulator field from an explicit null in the sector mutation. Omitted ownership must not be converted to null on updates.
- Continue using the existing governed configuration commands; no schema migration, access-policy change or bulk cleanup is planned.
- Existing regulator links remain intact. Creating unassigned master data does not by itself make a sector eligible for licensing or alter form, fee or supervisory ownership rules.

## Verification
- Add focused tests for unassigned creation/import, preservation of existing ownership on edit, and master reads without a regulator filter. Check existing governed-write regressions without weakening them.
- Exercise the real screen modules in an isolated browser with fixture responses: no regulator dropdown or column, retained parent columns/selectors, creation and edit payloads, import behavior, and visibility of unassigned parent/child data.
- Check desktop and mobile presentation, loading/error states and read-only permissions.
- Read the fresh build checks and report isolated verification separately from any real signed-in journey. Do not create business records, use the owner’s account, send email or publish.

## Completion criteria
New sectors and imports remain unassigned, existing links survive edits, the Regulator column/dropdown are absent, and readable sector/sub-sector/category master data remains discoverable with correct parent relationships.
