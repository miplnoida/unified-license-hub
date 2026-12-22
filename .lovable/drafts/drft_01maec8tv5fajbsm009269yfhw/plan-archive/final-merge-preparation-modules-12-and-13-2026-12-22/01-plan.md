# Final merge preparation: Modules 12 and 13

Target 20-30 minutes, run in one pass with no pause between steps. Nothing is accepted, published or changed in the app's own data.

## What was confirmed just now

- The app's database changes now run to 0225 (Module 09 uses 0212-0221, Module 08 uses 0222-0225). This draft's 17 changes are numbered 0212-0228, so they collide and move to 0226-0242.
- The server currently lets an examination move to the final-report step without checking draft findings and corrective actions.
- Examination reports are readable only by examination staff in scope; institution users have no read route.

## Steps

1. Update from the app (3 min)
   - Bring the latest app version into this draft. The update runs after the turn in which it is requested, so the remaining steps continue in the follow-up turn it triggers.
   - Confirm every Module 08 and Module 09 file, change entry and rule arrived unchanged.

2. Renumber this draft's changes (5 min)
   - Move 0212-0228 to 0226-0242 after the app's entries, in the same order, with dates later than the app's newest.
   - Update the undo scripts, tests, roadmap and report references to the new numbers.
   - Run the migration validation until clean.

3. Server rules (8 min), new changes numbered from 0243
   - Final-report step: refuse while any finding is still in draft, or any issued finding lacks a corrective action or management response, matching what the screen already enforces.
   - Issued reports for institutions: a read-only list for a current, approved user of the examined institution, returning only officially issued reports. Draft reports, internal notes and confidential findings are never returned. A small "Issued reports" section is added to the institution's examination page.
   - Published risk rating for examiners: kept as built, read-only, and recorded as approved.

4. Checks (8 min)
   - Institution information-request notice confirmed on the institution user's screen; no real email.
   - Findings and corrective actions rechecked for an in-scope officer, an officer under another regulator, and the two institution users, including the findings screens outside Modules 12-13.
   - Focused automated tests added for: final-report prerequisites, issued-report access (own institution, other institution, draft report), regulator isolation of thematic reviews and prudential findings, and closed-record refusals.
   - Build, typecheck, migration validation and the focused tests run.

5. Records and save (5 min)
   - Architecture notes: rules added for thematic review scope, prudential finding scope, final-report prerequisites and institution report access.
   - Workbook v13, functional tracker and the 33-case report updated. Any case whose recheck fails is set to FAIL or PARTIAL, not left as PASS.
   - Everything saved to this draft's history.
   - One merge-readiness report: old-to-new number mapping, conflicts resolved, test results, remaining blockers.

## Rules that hold throughout

- No app change is overwritten; where both sides touched the same file, the app's version is kept and this draft's change is re-applied on top.
- No new test data beyond what a check strictly needs; no screen redesign; no change to approved policies.
- AML/CFT freeze untouched. No real emails.
- The draft is not accepted.

## Technical details

- Renumbering follows the draft migration-history repair procedure: main's journal entries, SQL files and snapshots byte-exact; draft entries appended with idx 226-242, strictly increasing `when` greater than main's newest and than the newest applied `created_at`; snapshot `prevId` chain relinked; `drizzle-kit check` clean. This draft's database has already applied these migrations, so `lov_database--migration_history` inspect is run first and its reconcile plan used if rows no longer match.
- Final-report gate goes into `examination_transition_stage` (prudential only), raising named errors the screen already maps.
- Institution report access: a SECURITY DEFINER read function using `entity_membership_current` / `entity_link_current`, filtered to issued status and a fixed column list; the existing restrictive policy on `examination_reports` stays as is.
- Tests live under `src/test` beside the existing examination tests; database-rule tests run in a rolled-back transaction with QA personas.
- Undo scripts in `.lovable/reviews/m12-m13-2026-12-22/sql` renamed and extended for the new changes.
