# Checkpoint 24 Dec 2026, second (draft only) - Recommendation: HOLD

## Regulator boundary (changes 0333-0340)
- Existing defect, not a regression: the earlier list and approval rules never checked the regulator.
- One rule: application_within_responsibility_for (licensing / finance / fit and proper). Lists use application_read_keys, equal to the rule for all 11 practice accounts.
- The 0331 sector-only exception is removed; an application with no regulator is Super Administrator only and listed in the queue.
- Tests: application_regulator_boundary.sql, staff_open_work_safeguard.sql, staff_sector_responsibilities.sql (own people via _own_people.sql).
- Speed with 2,000 temporary applications (removed): perf-before.txt / perf-after.txt.
- Background services: background-access.txt. Refusals for modules 01, 03, 04, 08: negatives-01-04-08.txt.
- Rollback definitions: 10-, 11-, 12-, 13-, 14-before.sql. Not rehearsed.

## Journeys complete on screen
APP-2026-000004 -> LIC-2026-000001 (Banking, Officer A, corrected and resubmitted); APP-2026-000005 -> LIC-2026-000002 (Banking, Officer C, reassigned A to C);
APP-2026-000003 -> LIC-2026-000003 (Real Estate, Officer A). Each: Finance verification, independent approval.
APP-2026-000002: defect evidence, excluded. Two 'Boundary check' remarks were added to it by officer-101 during the background check; its unauthorised approval is unchanged.

## Cases
- Scenarios shown: 1-9, 13-18, 21-24, 27. Not completed: 10, 11, 12, 19, 20, 25, 26, 28 (10, 11 and 25 have database-test evidence only).
- Regression, main steps shown, formal sign-off open: T01-01-A, T01-05-A, T02-05-A/B/C, T03-01-A/B, T04-01-A/B, T04-02-A/B, T04-03-A, T04-04-A/B, T04-05-A/B, T08-01-B, T19-02-A/B.
- Regression not completed: the other 44, including T01-01-B/C, T01-05-B/C, T03-01-C, T03-06-A/B/C, T04-01-C, T04-02-C, T04-03-B/C, T04-04-C, T04-05-C, T19-01-A/B/C, T19-02-C, T19-04-A/B/C, T12-01, T12-04, T13-02 and all remaining modules 05, 06, 07, 09, 10, 14-18 cases.
- Supplementary checks: 0 of 6. Background access checks: 3 of 3.
- Not started: independent review, full test suite, migration replay, rollback rehearsal, staff impact assessment, workbook, final report.

## Known, not fixed
- A Finance officer without application view sees no applicant name or application number in Payments (existing).
- Institution and licence records stay readable by staff of another regulator (existing, outside this scope).
- Application queue takes about 4 s with 1,600 applications (was over 8 s and failed); live volume not measured.
- Form publish logs a refused write; db/snapshots/02 needs a patched copy.
- The T08-01-B direct fee-setting check used a wrong field name; repeat it.

## Continue
Copy scripts to /tmp/ss, run lib.py/api.py. Next: prerequisites for modules 12-13 (reuse .lovable/reviews/m12-m13-2026-12-22/harness; plans read prudential_risk_of_record), then the pending cases.
