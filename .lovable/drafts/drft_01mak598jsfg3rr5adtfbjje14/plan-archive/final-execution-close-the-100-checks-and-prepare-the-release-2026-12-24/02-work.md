# Cases and rules

## Batches

| Batch | Cases |
|---|---|
| One step missing | T01-01-A/C, T01-05-A/C, T02-05-A/C, T03-06-A/C, T04-01-A, T04-04-A/C, T13-02-A |
| 1 Configuration, identity, licensing | T04-01-C |
| 2 Planning and examinations | T13-02-B/C |
| 3 Post-licensing and Fit & Proper | T05-01-B, T05-04-B, T06-01-B, T07-07-A, T09-03-B, T09-04-B, T10-02-B |
| 4 Findings, enforcement, correspondence | T14-04-B, T15-04-B, T15-06-B, T16-05-C |
| 5 Documents, reports, platform | T17-03-A, T18-01-C, T18-02-B, T19-01-A/B/C, T19-04-A/B/C |
| 6 Responsibilities and security | Scenarios 10, 11, 12, 19, 20, 25, 26, 28; W-01, R-03, D-08, C-01, C-03, E-04; three background checks |

T04-04-A/C need a licence type that requires a Fit & Proper check, because the three finished journeys did not require one.

## Rules while working

- Each case is judged against its wording in the certification workbook.
- Critical and High defects: fix the cause and retest at once. Medium: fix only if it blocks a case or real use. Low: record it.
- After 5 to 8 minutes without progress, save the evidence, record the blocker, continue with independent cases and return at the end.
- Records are created through the screens. Direct requests are used only to prove refusals or to read back.
- APP-2026-000002 and SP-2026-00001 stay as defect evidence. SP-2026-00009 is not counted.
- Existing configuration, roles, ownership, forms, fees and workflows stay unchanged. Open work is never reassigned silently.
- After every batch: case results, tracker, defect register and a saved version.

## Release checks

- Independent code review of the whole draft, with findings fixed or listed.
- Full automated test suite, all database access tests, build and typecheck.
- The combined database changes replayed on a separate copy with representative data, then a rollback rehearsal there.
- Proof that test accounts, credentials and example records cannot reach the app.
- Read-only staff impact script: who gains or loses access, ended responsibilities, and open work without an eligible officer. It also lists officers who lose plans and examinations outside their sectors.
- AML/CFT access compared before and after.

## Final report

One report with the 28 / 63 / 6 / 3 table, open case IDs, defects fixed and unresolved, test results, migration compatibility, staff impact, AML/CFT compatibility, actual time spent and ACCEPT or HOLD. Historical, draft and main-app results are kept separate.
