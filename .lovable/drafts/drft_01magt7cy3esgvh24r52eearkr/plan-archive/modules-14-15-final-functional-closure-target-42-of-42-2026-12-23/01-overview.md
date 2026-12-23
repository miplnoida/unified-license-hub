# Modules 14–15: final functional closure (target 42 of 42)

## Where we start (checked just now)

- Code is at the reviewed commit `ae36e7ef4`, with database changes through 0287.
- Workbook v18 already records Module 14 at 18 of 18 PASS and Module 15 at 23 of 24 PASS, split between main-environment and isolated-draft results. T15-08-A is PASS (isolated draft, XCD). No documented PASS is missing, so nothing needs restoring.
- The only open case is T15-03-B (Partial): the full redress journey was never shown on screen after the prerequisite fix.
- Saved evidence for the 41 passed cases is in `.lovable/reviews/m14-m15-2026-12-22/evidence/` (39 files). These cases will not be rerun.
- This draft's data is empty of test records: one placeholder account, no institution, no licence, no complaint types and no complaints. Roles, permissions, regulators (including QA-B1) and sectors are present.

The empty data is the main risk to the 45–60 minute target: every account and prerequisite for the journey has to be created first.

## Steps

1. Reconcile (5 min)
   - Re-read the T15-03-B acceptance text in the workbook and the saved redress evidence.
   - Record in the tracker that the starting position matches (18 + 23), with no rerun.

2. Prepare the test environment (10 min cap)
   - Add example data to this draft only: QA-B1 Complaint Officer, independent Complaint Supervisor, Enforcement Supervisor, Super Administrator, an out-of-scope officer from another regulator, one licensed QA-B1 institution with a Primary User, plus the complaint types and redress types the screens need.
   - All accounts use synthetic `@qa.olras.invalid` addresses, so email is withheld; confirm that suppression before any notice is triggered.
   - No production data, no real emails, payments or external calls.

3. Complete T15-03-B through the normal screens
   - Create a complaint and take it through intake, jurisdiction, investigation plan and allegations as the Complaint Officer.
   - Before outcome review: show redress is refused (on screen and at the server).
   - Complete outcome review, record redress, record completion with evidence.
   - Show the completing officer cannot verify; show the Super Administrator who completed cannot verify either.
   - Verify as the independent supervisor; reload and confirm the verified status persists.
   - Check audit history names the completing and verifying officers.
   - Refusals: signed-out, institution user, out-of-regulator officer, read-only staff; a redress record paired with another complaint's ID.
   - Confirm closure is refused while required redress is unverified and allowed afterwards.
   - Any confirmed defect is fixed at its cause, then that step is retested. A defect with no progress after 5–8 minutes is parked and reported.

4. Targeted regression (15 min cap)
   - Module 14 and Module 15 high-risk paths from your list, only where a fix in step 3 touches them or saved evidence is insufficient. Otherwise the saved evidence stands.
   - Separation-of-duties rules, the Enforcement Supervisor's publication permission and public publication fields stay as they are.
   - The existing-investigation data correction plan is not executed.

5. Merge readiness and records
   - Re-check the migration journal; number any new change after the latest entry.
   - Run the focused tests for any changed rule, and read the build and type check result.
   - Update the workbook (v19), tracker, defect register and the consolidated 42-case report, keeping main and isolated-draft results separate.
   - Save progress after each group. Nothing is accepted, merged, published or deployed.

## Final report

Module 14 out of 18, Module 15 out of 24, overall out of 42, the exact T15-03-B screen evidence, defects fixed, remaining blockers, migration compatibility, test and build results, and a merge-readiness recommendation. T15-03-B is marked PASS only if every step above is evidenced.
