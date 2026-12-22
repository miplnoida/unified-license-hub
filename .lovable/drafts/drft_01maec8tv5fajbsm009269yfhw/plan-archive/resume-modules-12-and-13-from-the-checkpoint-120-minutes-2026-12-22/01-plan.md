# Resume Modules 12 and 13 from the checkpoint (120 minutes)

This is the same approved work, continued. Nothing is restarted: the test institutions, accounts, published Prudential ratings and browser sessions are reused, and the seven passed cases are left alone unless a fix touches them.

## Where things stand (checked just now)

- All earlier work is saved in this draft's history; nothing is unsaved.
- The app has exactly one error left, in the plan activities panel (the approve/reject dialog). It is a one-line fix.
- Database change 0212 (annual plan and plan changes) is applied in this draft; its undo file is still missing.
- None of the 26 open cases has been run yet: 7 of 33 passed.

## Steps

1. Unblock (10 min)
   - Fix the one error, confirm the preview opens, review the five plan screens and 0212, save.

2. Module 12 - 15 cases (40 min), each feature tested in the browser straight after it is fixed
   - T12-01 annual plan from published ratings, approved by a different officer; out-of-scope officers cannot see it (DEF-E3-81, -83).
   - T12-04 plan changes: reassign, defer, amend, each with a reason and a second officer's approval.
   - T12-05 calendar and follow-up.
   - T12-03 thematic review across the three institutions.
   - T12-02 off-site review.
   - Save after each group.

3. Module 13 - 11 cases (55 min), one connected examination
   - Start the examination from the approved plan (new server operation; switch the button on).
   - Scope defined and approved by a different officer (DEF-E3-55, -64, -76).
   - Team and work programme (T13-02-A/C).
   - Information request issued; new institution screen to answer with documents (DEF-E3-51).
   - Exit meeting (T13-05-B/C).
   - Closure with its mandatory gates enforced (DEF-E3-60, -62, -69).
   - Save after each group.

4. Final verification (15 min)
   - Focused automated checks, build check, permission, regulator-isolation and independent-approval refusals.
   - Undo files for every database change.
   - Workbook v11, tracker, one consolidated 33-case report, save.

## Rules kept

- PASS only after a completed screen journey and a reload showing the saved result.
- No weakened approval, security or regulator boundaries; AML/CFT freeze untouched.
- No real emails, no accept, no publish; database changes stay in this draft and reach the app only if the draft is accepted.
- Blocked for more than 5-8 minutes: record it and move to an independent case.
- If the run is cut off: everything saved, exact continuation point and case-by-case actual results reported; nothing unverified marked as passed.

## Technical details

- Error: `src/components/supervision/PlanActivitiesPanel.tsx` line 148, `decision` read on a union without narrowing.
- Latest migration in this draft is 0212; the next number is checked against main before adding (`examination_create_from_plan`, scope approval, institution response to information requests, closure gates).
- `EXAM_FROM_PLAN_READY` is switched on once the server routine exists.
- Browser harness: `.lovable/reviews/m12-m13-2026-12-22/harness/` with the chromium 1255 path.
