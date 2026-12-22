# Reconcile the certification workbook, then finish the remaining open cases

## Confirmed starting position (read today)

- Workbook v16 case rows: 287 PASS, 14 Partial, 3 Blocked, 65 Not tested, of 369.
- Module 08 in v16: 1 PASS, 2 Partial, 12 Not tested. Workbook v12 and the Module 08 report record all 15 as PASS. The 14 lost results are T08-01-A/B/C, T08-02-A/C, T08-03-A/B/C, T08-04-A/B/C, T08-05-A/B/C.
- After restoring them: 301 PASS, 12 Partial, 3 Blocked, 53 Not tested.

## Step 1 — Workbook reconciliation (5–10 minutes, no retesting)

1. Build workbook v17 from v16. Copy only the 14 Module 08 rows (status, actual result, evidence, tester, date) from v12. Every other row stays exactly as v16 has it, so other developers' results are preserved.
2. Recalculate the Status Summary, Dashboard and Modules totals from the case rows, so module totals and the overall total agree.
3. Add an "Environment" column to Test Cases with two values: "Main environment" and "Isolated draft". Modules 14–15 results accepted from the draft are marked "Isolated draft"; the summary shows the two PASS counts separately and does not add a main-environment claim for them.
4. Add a short "Reconciliation 22 Dec" sheet listing the 14 restored rows and their source.
5. Update the functional tracker and roadmap to the same figures. Save.

## Step 2 — Remaining open cases, business functionality first

Each group follows the same routine: read the cases, run them through the normal screens with QA-B1 test accounts, fix what fails, retest, then save the workbook, tracker and a commit before the next group. Cases that already pass are not rerun unless a fix touches them.

| Order | Module | Open cases |
|---|---|---|
| 1 | 05 | 13 (T05-01-A/C, T05-03-A/B/C, T05-04-A/C, T05-05-A/B/C, T05-06-A/B/C) |
| 2 | 16 | 13 (T16-02 to T16-05 all, T16-06-C) |
| 3 | 17 | 13 (T17-01-A/C, T17-02 all, T17-03-A/C, T17-04 all, T17-05 all) |
| 4 | 19 | 17 (T19-01-A/B/C, T19-03-A/C, T19-05 to T19-08 all) |
| 5 | 01 | 4 (T01-04-A/B/C, T01-05-A) |
| 6 | Single leftovers | T02-06-B, T10-01-A, T15-03-B |

Module 11 (AML/CFT, 5 Partial) is not included: the standing AML freeze says no AML certification runs without a separate owner instruction. Those 5 stay as recorded and are listed in the report as waiting on that instruction.

## Rules for the run

- Test accounts and the QA-B1 test regulator only; no real emails or charges.
- A decision only the owner can make is asked as a question while work continues on other cases; the affected case is held, not guessed.
- Any change to who can see or do something is noted in the report with what changed.
- Nothing is merged or published.

## Step 3 — One consolidated report

At the end: one PDF and the final workbook, showing per module the before and after counts, issues found and fixed, what is still open and why, what was not checked, and main-environment versus isolated-draft PASS counts.

## Technical details

- Workbook built with a script from v16 (openpyxl), written to the Files folder as `OLRAS_Master_Certification-E3_v17.xlsx`; later saves bump the version per feature group.
- Database changes go through migrations with a saved rollback note under `.lovable/reviews/`; focused tests added for each rule fixed.
- An independent code review runs once before the final report.
