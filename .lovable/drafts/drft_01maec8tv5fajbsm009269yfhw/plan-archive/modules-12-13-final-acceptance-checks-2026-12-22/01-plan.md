# Modules 12–13: final acceptance checks

Complete one 10–15 minute execution cycle in this draft. No automatic acceptance or publishing, no main-database writes, no AML/CFT changes, no repeat of the 33 completed journeys, and no unnecessary accounts or example data.

## Confirmed starting point

- The separate functional tracker has no Modules 12–13 closure entry; the consolidated report records Module 12 15/15 PASS and Module 13 18/18 PASS in the isolated draft.
- The institution report reader currently allows only issued Final reports. The existing staff process independently reviews, approves and issues draft-type reports for management response. This draft already contains one issued draft-type report, two issued Final reports and one unissued Final revision.
- The locally available main reference ends at migration 0225; this draft ends at 0244. Compatibility with the latest available main version must still be checked before the final recommendation.
- The previous report leaves institution overview findings, findings reports and read-only officer permissions unresolved.

## Execution order

1. **Released reports and permission checks — 4 minutes**
   - Extend the existing institution report reader to include formally issued management-response reports as well as issued Final reports, using the existing release status and issuance timestamp, not report type alone.
   - Keep own-institution current membership mandatory and return only the institution-facing report fields. Internal working drafts, confidential finding records, internal notes and other institutions remain inaccessible.
   - Reuse the existing issued management-response report for browser verification and extend the rolled-back permission tests for released, unreleased and other-institution reports.
   - Inspect the read-only officer's actual existing permissions and regulator responsibility. Verify access and refusal against those permissions; correct only a confirmed mismatch without adding role permissions or widening regulator scope.

2. **Findings regression — 4 minutes**
   - Check institution overview findings and the authorised findings-report generator with the existing responsible officer, read-only officer and out-of-scope officer.
   - Confirm authorised visible findings remain attributable to the right institution; confidential findings are withheld from unauthorised readers; outside-scope findings and corrective actions do not appear in either path.
   - Fix only failures introduced by the tightened access rules and run targeted tests. Record a blocker rather than bypassing permissions or claiming an unexercised path passes.

3. **Compatibility and checks — 3 minutes**
   - Compare the latest available main migration journal and preserved migration files, leaving 0000–0225 and 0226–0244 unchanged. Do not redo reconciliation unless new divergence is actually found.
   - Record any necessary new additive report-access migration after the verified last entry. It changes only this draft now; accepting later carries the structural change into the app, but this draft's data never moves.
   - Run the existing server permission/approval checks and focused findings/report tests. Read the current build result; run the prescribed typecheck only if no current result exists or it timed out. Validate migrations through the supported migration process without altering existing history.

4. **Records, history and recommendation — 3 minutes**
   - Update the separate functional tracker, certification workbook and consolidated report: Module 12 15/15 PASS and Module 13 18/18 PASS are isolated-draft results, retained only subject to affected regression passing. Main-environment verification remains not performed.
   - Record the formal-release rule in architecture notes and project memory; preserve all unrelated developers' work.
   - Save completed changes to draft history and provide one final acceptance recommendation with migration compatibility, build/typecheck results, exact targeted-test counts, remaining functional/security blockers and unverified items. Nothing is automatically merged or published.

## Acceptance criteria

Recommend acceptance only if released-report isolation, existing-role access, institution overview findings and findings-report regressions pass, current build/typecheck and targeted tests are clean, and migration compatibility is confirmed. Otherwise recommend holding acceptance and name the precise blockers. Historical 33-case PASS totals are not main-environment certification and are not a substitute for these checks.

## Technical details

- Extend `entity_examination_reports()` rather than exposing `examination_reports` directly; retain the restrictive staff-only direct-read policy and `examination_institution_user` current-membership predicate.
- Use the existing issued status and issuance timestamp as the release boundary for both report types; do not grant access merely because a report is approved or the examination reached management response.
- Extend `scripts/verify-m1213-examination-rules.sql` and reuse the existing browser harness; assertions must include actual returned record identities and forbidden content, not only row counts.
- Compare role permissions with server predicates and route gates before changing any read-only access path. Do not change AML/CFT predicates.
- Keep an undo script for any new migration and preserve all existing migration files and journal entries.
