# Modules 12 and 13: final merge-readiness work

One execution cycle, 30 minutes at most, with no pause between activities. The 33 completed cases, the migration reconciliation and the setup are not repeated. Existing test accounts and examinations are reused.

## Starting point (checked now)

- The draft has no unsaved changes.
- Database changes end at 0242; the app's 0000–0225 and this draft's 0226–0242 stay exactly as they are.
- The examination stage routine already refuses leaving the final-report step before the report is issued; the step into the final report is the one to tighten.
- Examination reports are currently readable only by staff with responsibility for the examination.

## Activities

1. Final-report prerequisites on the server (5 min)
   - Compare the checks the closure screen applies before the final report with what the server refuses.
   - Make the server refuse the same cases, including a draft or issued finding without a corrective action.
   - Retest on a new test examination: refused while a prerequisite is missing, accepted once met.

2. Issued reports for institution users (6 min)
   - An approved, current user of the institution can open only reports officially issued to that institution.
   - Drafts, unapproved versions, confidential findings, workpapers and internal notes stay hidden.
   - Show issued reports on the institution's examination page.
   - Check with the Meridian and Windward institution users: own issued report opens, the other institution's does not, a draft report does not.

3. Information-request notice on the institution portal (3 min)
   - Send one new request on an open test examination and confirm the notice appears in the institution user's notifications on screen.
   - No real email: confirmed from the queue record only.

4. Regression on findings and corrective actions (5 min)
   - Finding list, finding record, corrective actions, Entity 360 findings and the findings report for: responsible officer, same-regulator supervisor, other-regulator officer, read-only officer.
   - AML/CFT findings opened read-only to confirm the prudential limit did not change them. Nothing in AML/CFT is modified.

5. Automated tests (5 min)
   - Server tests, run inside a rolled-back transaction, for: final-report refusal and acceptance, institution report access (own issued / other institution / draft), finding scope by regulator, thematic review scope, report approval by its preparer refused.
   - Run them with the existing focused tests.

6. Build, type check and migration validation (2 min)

7. Records (3 min)
   - Workbook v13, functional tracker, consolidated 33-case report, defect entries for anything found.
   - Architecture notes: thematic review scope, prudential finding scope, final-report prerequisites, institution report access.

8. Save everything to draft history, then deliver the final report with module counts, migration compatibility, build and test results, remaining blockers and the merge-readiness verdict.

## Rules that hold throughout

- No permission or approval gate is bypassed; no role is widened to make a check pass.
- Module 09, Module 08 and other developers' changes are left untouched.
- The draft is not accepted or published; the app's data is not changed.
- A case stays PASS only if its affected regression check passes; otherwise it is reported as reopened.

## Technical details

- New migrations start at 0243, after re-reading the journal at execution time.
- Final-report gate: extend the stage transition routine's `_to_stage = 'final_report'` branch; no new entry point.
- Institution report access: a membership-based read through `entity_membership_current`, limited to issued reports, exposed by a dedicated read routine returning only report fields meant for the institution; the existing restrictive staff policy on `examination_reports` is kept and extended rather than replaced.
- Undo files for each new migration go beside the existing ones in `.lovable/reviews/m12-m13-2026-12-22/sql`.
- Server tests live with the existing verification SQL and are driven from the test runner; fixtures grant test roles as the test super administrator inside the rolled-back transaction.
