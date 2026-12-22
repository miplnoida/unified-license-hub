# Modules 14 and 15 — complete the 25 open cases

## Goal
- Module 14 (Findings, remediation & actions): 18 of 18 PASS. Open today: 12.
- Module 15 (Complaints, investigations & enforcement): 24 of 24 PASS. Open today: 13.
- A case is marked PASS only after the browser journey, a saved-record read-back and its refusal checks. Anything not demonstrated stays open with its exact blocker.

## Starting point (read from workbook v14 and the tracker)
- Module 14 open: T14-01-B, T14-02-A, T14-02-C, T14-03-A, T14-03-C, T14-04-A, T14-05-A/B/C, T14-06-A/B/C.
- Module 15 open: T15-01-C, T15-03-A/B/C, T15-04-A/B/C, T15-06-C, T15-07-A/B/C, T15-08-A, T15-08-C.
- The 17 cases already passed are re-run only where a fix touches them.
- DEF-E3-67 (raising a supervisory signal): the form fix is already built; its browser retest as a Conduct Analyst is still outstanding.
- Open findings-related defects to settle on the way: DEF-E3-58 (author can issue own finding), DEF-E3-59 (same officer accepts own corrective action), DEF-E3-85 (two ungated buttons).

## Steps
1. Preparation
   - Confirm email suppression for the QA accounts before any action that raises a notice.
   - Reuse the QA-B1 institutions, licences and the approved examinations from Modules 12–13; reuse existing QA accounts and add a missing persona only where no suitable account exists (examiner, supervisory officer, independent supervisor, conduct analyst/investigator, enforcement officer, decision maker, institution user, out-of-scope officer).
   - No findings, complaints, investigations or decisions are pre-loaded: each is created through the screens.
2. Module 14 — one connected journey
   - Raise a finding from an approved examination, with invalid and missing-field attempts refused.
   - Independent review and issue; corrective action with deadline issued to the institution.
   - Institution user responds with evidence; officer returns it once, institution resubmits, history kept.
   - Independent verification and closure; closure by the maker, by an unauthorised user and by another regulator refused.
   - Overdue action escalates exactly once (a second run creates nothing new).
   - Reopen / repeat finding keeps the earlier closure and links the consequence.
   - Counts checked on the register, the examination and Entity 360; confidential findings hidden from institution users.
3. Module 15 — connected journeys
   - Public complaint → reference → staff registration read-back by a second role.
   - RFI to the institution, institution response, adjudication and redress, with complainant private details withheld.
   - Supervisory signal raised as Conduct Analyst (DEF-E3-67), complaint escalated to an investigation with evidence and linked records.
   - Enforcement: representation, independent decision, appeal with an independent reviewer, sanction monitoring and published outcome showing only publishable fields.
   - Refusals: unauthorised user, maker approving own decision, other regulator, other institution, missing evidence/rationale, changes to closed records, repeated runs creating duplicates.
4. Fixes
   - Each failure is fixed at its shared cause, retested in the browser, and the touched Modules 12–13 findings and corrective-action cases are re-run.
   - A problem that makes no progress in 5–8 minutes is recorded with its blocker and the next independent case continues.
   - AML/CFT stays frozen and untouched. No penalty amounts, appeal rules or deadlines are invented; existing configuration is used.
5. Close-out
   - Focused automated tests for every changed rule; clean build.
   - Workbook v15, functional tracker, defect register, and one consolidated Modules 14–15 report listing all 42 case IDs with previous and latest status, defects, record references, blockers, database changes, test results and a merge-readiness recommendation.
   - Progress saved after each feature group.

## Limits
- All work stays in this draft's own data, with QA accounts only. No real emails, payments or outside services.
- Nothing is accepted, merged or published by me.
- Database changes made here reach your app only if the draft is accepted; the draft's own records never move to the app.
- Decisions only you can make (for example whether an author may issue their own finding) are asked as they come up, while the other cases continue.

## Technical details
- New database changes continue the existing numbering after 0250 through the migration tool, each with a rollback script under `.lovable/reviews/`; numbering is re-checked against the latest main before close-out.
- Findings and corrective actions keep the single existing workflow and the regulator-scope helpers from Modules 10–13; enforcement obligations keep changing status only through `enforcement_obligation_set_status`; duplicate-complaint scoring keeps its single engine.
- New action buttons use `PermissionGate` with the permission the server command enforces.
- Browser checks use separate signed-in personas per role; API calls only for read-back and refusal tests.
