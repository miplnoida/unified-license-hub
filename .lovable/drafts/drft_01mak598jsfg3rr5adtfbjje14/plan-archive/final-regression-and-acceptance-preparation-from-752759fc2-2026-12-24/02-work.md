## Order of work

Each group is saved as soon as it is finished.

1. **Four confirmed issues.** Apply the fixes above, each with an automated test. Also view the missing-regulator notice on screen, and confirm ordinary officers cannot open that record by list, search or direct link.
   - Queue target: under 3 seconds with 2,000 temporary applications, which are then removed. Results are compared with saved copies for every practice account, filter, sort order and page, including counts and priorities.
   - T01-04-A/B/C: trace the original evidence, or rerun the three cases.
2. **Eight open scenarios:** 10, 11, 12, 19, 20, 25, 26 and 28. Then check the other 20 against their full criteria before closing them.
3. **19 demonstrated regression cases.** File the evidence for each, and repeat the fee-setting refusal in T08-01-B with the correct field.
4. **44 remaining regression cases,** in this order:
   - Planning and thematic reviews (T12-01, T12-04), then examination (T13-02).
   - Returns (T09-03-B, T09-04-B), then prudential (T10-02-B).
   - Fit & Proper (T05-01-B, T05-04-B), then findings (T14-04-B).
   - Complaints and enforcement (T15-04-B, T15-06-B), then correspondence (T16-05-C).
   - Documents (T17-03-A), reports (T18-01-C, T18-02-B), licence lifecycle (T06-01-B) and licensee portal (T07-07-A).
   - Remaining configuration, Entity 360, licensing and platform cases (modules 01, 03, 04 and 19).
5. **Six supplementary checks:** W-01, R-03, D-08, C-01, C-03 and E-04. Repeat the three background access checks if a later fix touches them, then close them formally.
6. **Release checks.** Independent review, full test suite, build and type check, migration replay on populated earlier data, rollback rehearsal, comparison with the main app's latest changes, AML/CFT unchanged, and no test records able to reach the live app.
7. **Real staff impact assessment.** A read-only check listing who gains or loses access to applications and institutions, and any open work left without an eligible officer.
8. **Documents and final report.** Update the workbook, tracker, defect register and architecture notes. Keep earlier certification, isolated-draft and main-app results separate. The report covers every item you listed, including unresolved defects, actual elapsed time and an ACCEPT or HOLD recommendation.

## How results are counted

- A case passes only when its full workbook criteria are shown on screen, with the saved record read back and refusals checked.
- A confirmed defect is fixed at its cause and retested, along with anything it affects.
- A case that cannot be completed is reported as open with its reason. Results are never rounded up to reach a target.

## Limits that stay in force

- Role permissions, configuration, regulatory ownership and existing data are unchanged.
- AML/CFT stays frozen. If the institution rule would change what any AML/CFT user can read, that part is held for your decision.
- APP-2026-000002 stays as defect evidence and is never counted.
- Test payment route only, and no real emails.
- If this draft cannot read real staff records, you receive the exact read-only check to run, and the recommendation stays HOLD until you have reviewed its result.
- Nothing is accepted, merged, published or deployed.
