# Modules 12 and 13 — final closure (45 minutes)

Target: Module 12 15/15, Module 13 18/18, clean build and focused tests, everything saved, workbook, tracker and 33-case report updated, merge-readiness statement.

Starting point (from the roadmap checkpoint read just now): 30 of 33 cases verified on screen; T12-02-A/B/C not started; the Meridian off-site review EXM-2026-00002 is still Planned; database changes 0212–0225 are in this draft; the undo file for 0212 is missing. The working tree shows no unsaved changes.

## 1. Save existing work — 3 min
- Confirm the draft history holds everything; save anything left over.
- Reuse the existing QA accounts, institutions, examinations and published risk ratings. No test data is recreated.

## 2. Off-site reviews T12-02-A/B/C — 15 min
- Run the full off-site review on EXM-2026-00002 (Meridian) against the workbook's acceptance criteria: scope, financial returns and published risk shown, observations, findings, independent approval, follow-up.
- Check mandatory entries, who may act, regulator scope (out-of-scope officer, read-only officer, other institution) and that everything is still there after reload.
- Build any missing business step straight away; park a non-critical problem after 5 minutes without progress.

## 3. Remaining defects — 15 min
- Thematic reviews: reading and every operation limited to the authorised regulator scope, enforced on the server.
- Prudential Supervisor can start but not progress a thematic review: align the permission the server asks for with the approved role, with no unrelated role and no blanket grant; remove the temporary Conduct Supervisor grant from the QA accounts and retest with single-role accounts.
- Examination overview: show the real count of open corrective actions (RA-2026-00001 open).
- Information-request notice to the institution: verify in the held QA notification queue; no real email.
- Verify on screen: Approve Plan hidden from officers who cannot approve; corrected team-member picker; closed thematic review refuses a new finding.
- No reopening workflow for thematic reviews.

## 4. Final verification and reporting — 12 min
- Write the missing undo file for 0212; check every new database change has one.
- Compare numbering with the latest main project before recommending acceptance; renumber only if there is a clash.
- Run the focused automated tests, the build and the type check.
- Retest the cases touched by a fix.
- Update the certification workbook (v11), the functional tracker and the consolidated 33-case report in Files.
- Save everything to draft history.

## Rules that hold throughout
- No pause between steps and no continuation question.
- PASS only after a completed screen journey plus read-back after reload; anything unverified is reported as such.
- Regulatory isolation and independent approval are never bypassed.
- The app's own data is not touched, no real email is sent, nothing is merged or published. AML/CFT freeze untouched.
- Database changes made here affect only this draft's data now; they reach the app only when the draft is accepted.

## Technical details
- Thematic scope: restrictive read and write rules on the thematic review tables and their child tables, using the same regulator-scope test the server already applies to conduct work; routines re-check scope.
- Thematic progress permission: change the routines' required permission to match the approved role mapping instead of adding roles; delete fixture `15-m1213-thematic-roles.sql` grants.
- Corrective-action count: fix the overview query/source so it counts open required actions linked to the examination's findings.
- New migrations continue from 0226 unless main has moved.
