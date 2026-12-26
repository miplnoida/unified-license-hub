## Phase 1: Save and close

1. Save the remaining screenshots, scripts and a fresh checkpoint note.
2. Review the ten demonstrated checks against their full wording. File PASS only where every criterion has evidence; otherwise do the missing step.
3. E-04: put a new step past its deadline, let the escalation job run, and confirm who was told, who was not, and that a second run sends nothing twice.
4. Correct the returns assignment rule and officer list, with tests for an eligible officer, one whose role does not reach the institution, another regulator's officer, and one without the review right.
5. Prepare the combined version of the two shared rules and rehearse it with the app's seven changes in a run that is cancelled at the end.

## Phase 2: Remaining business checks

Shared journeys, existing records and sign-ins:

| Journey | Closes |
|---|---|
| Finish Helena Marquis's Fit & Proper check, including committee refusals, then final approval of APP-2026-000006 | T04-04-A/C, T05-04-B |
| Institution page: licence, returns, cases and risk, with the regulator assignment read back | T01-01-C, T03-06-A/C |
| Licence renewal refusals and institution isolation | T06-01-B, T07-07-A |
| Prudential assessment refusals | T10-02-B |
| Correspondence deadlines and escalation | T16-05-C |
| Document search and download, permitted and refused | T17-03-A, D-08 |
| Dashboards and reports, by role | T18-01-C, T18-02-B |
| Activity log and security events | T19-04-A/B/C |
| Open scenarios | 10, 11, 12, 25, 26, 28 |
| Background access, repeated on the current rules | three checks |

Licensing recheck: open the three licensed applications as applicant, officer, Finance and institution user, and confirm that each sees exactly what they should. No journey is repeated in full unless this fails.

Each result is recorded as it finishes, and work is saved after each group. Critical and High defects are fixed at their cause and retested. Lower ones go to the defect register.

## Phase 3: Combine and release checks

1. Update the draft from the app, keeping both sides' behaviour and the app's changes exactly as they are.
2. Retest only what the combination touches: final approval, post-licence requests, suspension and adverse matters, licence history, the application queue and country lists.
3. On that final version:
   - independent code review
   - full automated and database tests
   - build and typecheck
   - upgrade check with data present
   - rollback rehearsal
   - read-only AML/CFT comparison
   - stranded-work check on practice accounts, plus the read-only script for real staff
   - proof that test records cannot reach the live app

An AML/CFT weakness is reported as a release blocker for you to decide, not changed.

## Phase 4: Closure

Update the certification workbook (new version), functional tracker, defect register and architecture notes. One report with all 100 individual results, evidence, open defects and an ACCEPT or HOLD recommendation.

I won't stop between batches. If a platform limit stops the work, everything is saved first and the exact restart point is given. Nothing is accepted, merged, published or deployed.
