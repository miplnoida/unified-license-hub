# Modules 12 and 13 - continue from the saved checkpoint (90 minutes maximum)

This project is currently in plan mode, so nothing can be changed until this plan is approved. Approving it starts execution straight away, in one continuous run, with no further plans and no pauses between feature groups.

## Where the work stands

- Everything from the last run is saved (latest save: "Parked Modules 12-13: plan cases and examination scope verified").
- Structure changes 0212 to 0217 are in this draft. The undo file for 0212 is still missing.
- Setup, accounts, institutions, accepted returns, published ratings, the two supervisory plans and three examinations already exist and will be reused. No setup is repeated.
- Last step reached: the institution user could not see the examination information request; a fix was applied but not yet retested.

## Steps

1. Information requests (15 min) - T13-03-A/B/C
   - Retest the institution user's view of the request, then submit a document, review it as the officer, check response history, reload read-back, and refusals for another institution and an out-of-scope officer.
   - Fix the cause if the journey still fails.

2. Examination completion (20 min) - T13-05-B/C, T13-06-A/B/C, T13-01-A
   - Exit meeting and closure on the existing examinations.
   - Closure refused while findings, follow-up, the final report or information requests are outstanding; confidential findings hidden from those not entitled.
   - Close DEF-E3-60, DEF-E3-62 and DEF-E3-69 with retests.
   - T13-01-A counted only on the examination whose scope was approved by a legitimately independent officer; the Windward approval is kept as defect evidence only.
   - Hide the approval button from people the server would refuse; limit the team-member picker to eligible staff.

3. Off-site reviews (15 min) - T12-02-A/B/C
   - Reuse the three institutions, their accepted returns and published Prudential ratings. Build only what the workbook's acceptance criteria require and the app lacks.

4. Thematic reviews (20 min) - T12-03-A/B/C
   - One thematic review across the three institutions: per-institution assessment, findings, independent approval and follow-up.

5. Final closure (15 min)
   - Reconcile the earlier "11 passed" against the 12 case IDs listed, case by case.
   - Check all 33 cases against their original acceptance criteria.
   - Write the missing undo files, 0212 first.
   - Run the focused tests, the build and the type check.
   - Update the certification workbook, the functional tracker and the consolidated report; save.

## Rules

- PASS only after a completed journey on screen, a reload read-back and the applicable refusal checks.
- No weakened permissions, regulator isolation, second-officer rules or closure gates.
- A defect with no progress in 5 to 8 minutes is recorded and the next independent case starts.
- Work is saved after every feature group.
- Nothing is accepted into the app, published or emailed; the AML/CFT freeze is untouched.
- Any case not completed is reported as such.

## Deliverable

Module 12 target 15/15, Module 13 target 18/18, with case-by-case results, remaining defects, structure changes and build/test status.

## Technical details

- Next migration number is checked against main before each new migration (draft is at 0217).
- Harness: `.lovable/reviews/m12-m13-2026-12-22/harness/`; next script covers `entity_examination_requests` / `examination_data_request_respond` after 0217.
- Scope-approval evidence for T13-01-A: EXM-2026-00003 (approved by is1); EXM-2026-00001 excluded.
