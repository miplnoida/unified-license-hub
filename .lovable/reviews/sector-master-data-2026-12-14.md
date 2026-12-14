# Unassigned sector master data — 2026-12-14

## Owner decisions
New sectors are master data with no regulator association for now. Remove the regulator dropdown and only the Regulator list column. Keep parent columns and parent selections for sub-sectors/categories. Preserve existing links and do not publish.

## Changes
Master Configuration creates/imports sectors with null regulator ownership; ordinary sector edits omit ownership. The shared sector mutation preserves omitted ownership on updates but supports explicit assignment/null from other callers. The three affected master lists ignore Working Regulator; Services and the existing banner are unchanged. Existing permissions, governed writes, duplicate checks and hierarchy requirements remain intact.

## Checks
- 23 tests passed across sectorMasterData, sectorOwnershipPayload and f1MasterConfiguration.
- Fresh build check reported build OK after removing unsupported exact options from Testing Library tests.
- Isolated browser bundles the actual MasterConfiguration, master hooks, table, dialogs, import parser and governed-save client. Only layout/identity/permission context is replaced; all read/write requests go to local intercepted fixture responses.
- Sector add: dropdown/column absent; payload regulator_id null with a working regulator selected.
- Older associated sector edit: ownership omitted, existing fixture association retained.
- Actual Excel upload/parse/import: null ownership; manager shows imported sector after dialog closes.
- Sub-sector and category add/edit: unassigned parent visible; required hierarchy retained; parent columns present.
- Read-only user: add/edit controls absent. Read failure: error and retry shown, not empty data.
- Mobile 390×844: add-sector dialog fits screen. Desktop 1280×1800 checked. No browser page errors.
- Initial browser checks needed harness corrections: wait for import dialog closure before reading the resulting list; match sortable header accessible names including sort suffix.

## Evidence and limits
Browser script, fixture bundle and screenshots are under /tmp/browser/sector-master. All business names in these checks are isolated fixtures. No real data writes, account changes, emails, backend/schema changes, payments or publishing occurred. A real signed-in save journey remains unverified; isolated checks are not live certification evidence. Existing regulator associations were not cleared, and licensing/form ownership rules were not changed.
