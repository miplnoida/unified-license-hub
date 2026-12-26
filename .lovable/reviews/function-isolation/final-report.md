# Final function-specific responsibility correction — 2026-12-26

## Recommendation: HOLD

Do not accept or publish. The focused access correction is complete, but the operating model is not ready for the proposed real officers. The two proposed restricted licensing roles do not satisfy the live Real Estate workflow's exact role IDs. The owner has not approved the exact permission proposals or an eligibility-list-only adjustment. The remaining Saint Lucia/Apex staff responsibilities and real-account grants are deliberately not saved. End-to-end officer review and independent final decision with those proposals cannot be certified yet.

## Shortest safe resolution

1. Owner reviews the two exact licensing-only permission proposals in permission-review.md. Existing roles remain additive, so a new restricted role never removes unrelated rights already held.
2. Owner chooses whether the existing two Real Estate stages may explicitly list the new roles. Keep stage order, actions, readiness and independent approval unchanged; do not enable equivalence or grant standard broad roles as a workaround. Without this approval, keep workflows unchanged and HOLD.
3. After approval and final integration checks, a personally signed-in authorised administrator creates the approved packages and records the remaining responsibilities through governed screens. Do not repeat the completed regulator duties or IBR sectors.
4. Read back exact permissions, current sectors and independent stage eligibility; exercise Aarti's review and Anisha's independent decision in isolated scope before any real grant. Repeat the live read-only impact check. No main data writes were made by this correction.

## Current live staff/configuration — read-only verified

- Both approved licensing LEAD duties are present: Apex / Education & Training and International Bank Regulators / International Banks. Mandate enforcement is off.
- Anisha has active IBR licensing responsibility for AI Investment, International Banks and International Peace place. Aarti has no recorded responsibility. Neither has Saint Lucia/Apex additions.
- Existing role grants remain Aarti: Licensing Analyst; Anisha: Licensing Supervisor. No restricted roles or broad replacement roles assigned.
- Current Real Estate Licence Approval Workflow is ca9bbe0a-6d29-40b4-891b-861a214070c2. Stage 1 explicitly requires role 745d7e65-6d87-4014-9b7f-0cc9d07d0054; stage 2 requires b5c0d563-3923-4164-88d3-4b93bdb45509. No name-based substitution.

## Staff impact and stranded work

Proposed record coverage of 19 real open applications: Apex 4 (both), IBR 3 (Anisha), Saint Lucia 12 (Aarti all, Anisha 7). Zero are uncovered by the proposed sector/regulator model. This is NOT proof of workflow eligibility, actual saved staff coverage or operational completion. Two QA-B1 and twelve verification records were excluded from that real-work count. No currently open assigned application was identified as losing its assigned officer.

There are no open renewals, lifecycle matters or variations in the live status read. Three appeals remain open: two submitted and one panel review. Current real appeal permissions are held by Manjeet kumar and Rohit (Break-glass Super Administrator), not these proposed licensing-only packages. Appeal decision scope and panel independence have not been certified in this correction. Do not claim all operational licensing tasks are unstranded; workflow eligibility and appeal coverage remain explicit operational checks.

## Focused correction and checks

- Eight additive migrations 0396–0403 enforce function-specific cross-regulator authority for affected fees/payments/Fit & Proper/complaints/notices/conversations/supporting records and non-AML plans. Shared home-regulator and explicitly authorised cross-functional access retained.
- Initial/revised conversation assignees follow the proposed source linkage; unlinked assignments need correspondence-regulator overlap. AML-to-non-AML moves satisfy destination scope. Existing AML insert/update handling retained.
- Six affected database test files pass: function_specific_authority (20 assertions), function_supporting_records, aml_correspondence_and_assignee, record_boundaries, review_corrections, final_approval_combined. Every fixture rolls back. Tests cover initial and unchanged assignees, relinks, new destinations, home access, ended/future scope, private helpers, renewal exception, final/post-licence approval.
- Five focused app test files: 24/24 pass. Browser checks preserve the licensing queue and legitimate home-regulator complaint access. Those screens were checked before the final database-only assignee corrections; their affected rules were verified by final database tests.
- Production build passes; latest platform typecheck/build entries are clean.
- Full suite: 465 files pass, 10 fail; 3,648 tests pass, 17 fail, 3,665 total. The same 17 were recorded on main in the prior baseline run. Failing test sources are byte-identical to latest main, but latest main's full suite was not rerun here. Therefore the full automated gate is not an unconditional PASS. No unrelated failure or AML functionality was changed to force it green.
- Independent final read-only review confirms the identified insertion, relink, destination and section-scope gaps closed. Exact-role workflow issue remains owner HOLD.

## Migration and data preservation

- Latest inherited main: a9e6232211ea. All 331 inherited migration entries, SQL files and snapshots byte-identical; 73 draft additions recorded, strictly increasing timestamps. Eight additions belong to this correction. All applied in this isolated environment; history count 404.
- Earlier 45-routine rollback trial plus final four-routine split trial restore prior definitions exactly. All eight corrections replay together on representative populated draft records. This was a split rollback and combined final replay, NOT a single fresh replay of all historical migrations or a main downgrade.
- Trial terminates with EXPECTED_REHEARSAL_ROLLBACK deliberately. Eleven business/configuration/grant/history fingerprints are unchanged before, during and after; final applied history remains 404 with fingerprint ad49739082c64f1c7112057783bfedae. Original ownership, roles and configuration are not modified by these trials.
- Supported reconciliation verification flags only the journal/generated types as different from the pre-refresh tip; those differences are the tool-generated eight additions and schema regeneration. Roadmap manually retains both sides. Main's inherited migration files were separately verified exact.
- New migrations contain no test-account identities or auth-user writes. QA fixtures live in rollback tests and this draft's separate data, never in acceptance migrations. Accepting carries recorded structure/access-rule changes into the app automatically, but this draft's data never moves to the app.

## Remaining disclosures

- The platform reported that the draft update failed and preserved the changes made during it. Current files and saved corrections remain present. No further update or automatic acceptance was attempted; latest-main freshness must be confirmed before acceptance.

- E-04 remains INCOMPLETE: automatic scheduler execution was not demonstrated here.
- Pre-existing High AML/CFT portfolio-report cross-regulator visibility remains untouched under freeze and blocks publishing. This correction is not a new whole-AML certification.
- The historical 100 cases were not repeated. Workbook formatting and unaffected retesting are deferred.
- No acceptance, merge into the app, publish, deployment, email or real-account grant occurred.

## Evidence

See final-*.log, full-automated-tests.log, full-suite-baseline.json, build.log, migration-check.json, no-qa-transfer.json, rehearsal-trial-final.sql, permission-review.md and staff-impact-read-only.sql in this review folder. Earlier closure evidence remains preserved in staff-sectors. The read-only staff-impact script labels broad screening estimates and includes exact live workflow/configuration checks; it makes no changes.
