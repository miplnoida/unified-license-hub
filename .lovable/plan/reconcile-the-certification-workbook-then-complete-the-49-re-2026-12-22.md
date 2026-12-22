# Reconcile the certification workbook, then complete the 49 remaining cases

## Confirmed starting position (read today)

- Workbook v16 case rows: 287 PASS, 14 Partial, 3 Blocked, 65 Not tested, of 369.
- Documented results missing from v16, each with saved evidence:
  - Module 08: 14 cases, PASS in workbook v12 and the Module 08 report.
  - Module 05: 13 cases, recorded as all 18 passing in the isolated draft run of 21 December (roadmap and functional tracker).
  - Module 10: T10-01-A, PASS in the Modules 10–11 45-case report (12.00% and 12.50%).
  - Module 11: T11-01-A/C, T11-02-A, T11-03-A/C, PASS in the same isolated draft report.
- 287 + 14 + 13 + 1 + 5 = 320 combined functional PASS, leaving 49. This matches your figure.
- Not yet confirmed: the split of 213 main-recorded and 107 isolated-draft. It is counted in Step 1 from the evidence, and any difference is reported, not forced.

## Step 1 — Workbook reconciliation (maximum 10 minutes, no retesting)

1. Build workbook v17 from v16. Restore only the 33 rows above from their source records (status, actual result, evidence reference, tester, date). Every other row stays exactly as v16 has it.
2. Check each restored row against its saved evidence file. A row whose evidence is missing or contradicts the result is not restored and is listed as a discrepancy.
3. Add an "Environment" column: "Main environment" or "Isolated draft". The summary shows main-recorded PASS, additional isolated-draft PASS and combined functional PASS as three separate figures.
4. Recalculate Status Summary, Dashboard and Modules totals from the case rows so every total agrees.
5. Add a "Reconciliation 22 Dec" sheet listing each restored row and its source. Update the functional tracker and roadmap to the same figures. Save.

The AML/CFT freeze stays in place: the five Module 11 rows are restored as records only, with no AML testing, configuration or certification run.

## Step 2 — The 49 remaining cases, business functionality first

| Order | Group | Cases |
|---|---|---|
| 1 | Module 16 — Notifications and correspondence | 13 (T16-02 to T16-05 all, T16-06-C) |
| 2 | Module 17 — Document management | 13 (T17-01-A/C, T17-02 all, T17-03-A/C, T17-04 all, T17-05 all) |
| 3 | Module 01 | 4 (T01-04-A/B/C, T01-05-A) |
| 4 | T02-06-B account recovery; T15-03-B independent redress verification | 2 |
| 5 | Module 19 — business cases (configuration, workflows, governance) | 8 of 17 |
| 6 | Module 19 — technical and release-readiness cases | 9 of 17 |

Which nine Module 19 cases are technical is settled when the case texts are read at the start of group 5; all other 40 cases run first.

Each group: read the cases, run related ones together as connected browser journeys with existing QA accounts and fixtures, fix a shared cause once, retest, then save code, workbook and a checkpoint before the next group. No pause for approval between groups.

## Execution rules

- At most 5–8 minutes without progress on one defect; then record the blocker and move on.
- No rerun of cases already passed unless a fix touches them.
- PASS needs browser evidence, the result still there after reload, and the relevant permission and refusal checks.
- Security, regulator isolation and approval steps are never loosened to make a case pass.
- Migration numbering is checked against the latest main branch before each database change.
- QA-B1 test scope only: no real emails, payments or changes to real records. Nothing merged or published.
- A decision only the owner can make is asked as a question while other cases continue; the affected case is held, not guessed.

## Step 3 — Final deliverables

- Reconciled workbook (final version) and updated functional tracker.
- Defect register with fixed, open and blocked items.
- Build and test results.
- One consolidated remaining-case report, stating functional completion separately from comprehensive certification and production readiness.

## Technical details

- Workbook built by script from v16 (openpyxl) and saved to Files as `OLRAS_Master_Certification-E3_v17.xlsx`; later saves bump the version per group.
- Sources for restored rows: workbook v12 (Module 08), `.lovable/reviews/functional-tracker.md` (Module 05), `OLRAS_Modules_10_11_Consolidated_45_Case_Report_2026-12-22.md` (T10-01-A, Module 11).
- Database changes go through migrations with a rollback note under `.lovable/reviews/`; a focused test is added for each rule fixed.
- One independent code review before the final report.
