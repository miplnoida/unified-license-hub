# Modules 12–13 — accelerated functional completion

Goal: take the 26 open cases (Module 12: 15, Module 13: 11) to PASS through real screen journeys, fixing what blocks them, without redoing the 7 cases already passed. Approving this plan starts the work straight away; I will not pause between feature groups.

## What I checked just now

- Workbook v10 open cases: T12-01-A Blocked, T12-01-B Partial, the other 13 Module 12 cases Not tested; Module 13 open: T13-01-A, 02-A, 02-C, 03-A/B/C, 05-B/C, 06-A/B/C.
- This draft's data is empty for this work: no test accounts, no examinations, no supervisory plans, no thematic reviews, no published risk ratings.
- The planning, thematic review and examination areas all exist; database changes run up to number 0211.

## Steps

1. Setup (15 min cap)
   - Confirm outgoing email is held before any action that produces a notice.
   - Restore the saved supervisory configuration and QA setup files from the review folders.
   - Create three test institutions under one regulator and one under another, with minimal accepted returns, using the app's supported setup routes. Kept out of the example data file.
   - Create six test accounts on the reserved test address domain: analyst, supervisor, examiner, independent reviewer, institution Primary User, out-of-scope officer. Each holds only its own role, so role limits are proven by real journeys, not only by refusals.
2. Module 12 (50 min): annual plan (DEF-E3-81, -83) → off-site review → thematic programme across the three institutions → plan changes → calendar and follow-up. Positive, negative and reload checks together per group.
3. Module 13 (60 min): one examination started from the approved plan → scope approval (DEF-E3-55, -64, -76) → team and work programme → information request answered by the institution Primary User (DEF-E3-51) → exit meeting → closure (DEF-E3-60, -62, -69). Findings and report get a short regression only.
4. Regression and records (25 min): focused automated checks for every changed rule, build check, permission and regulator-isolation checks, workbook v11, tracker, checkpoint, one consolidated report for all 33 cases, all changes saved.

## Rules I will hold to

- PASS only with a completed screen journey, a reload read-back and the matching refusal checks. A case that cannot honestly pass is reported as Partial or Blocked with the reason and the exact continuation point.
- No weakened checks, permissions, regulator isolation or independent approval; no direct editing of records under test; no real emails; no change to the live app; no automatic accept.
- A defect with no progress after 5–8 minutes is checkpointed and I move on.
- Database changes made here reach the app only if this draft is accepted; each gets an undo file.

## Owner instructions added 08:10 UTC

- Risk ratings come from the existing Prudential assessment and risk-of-record publication (verified in T10-02). AML/CFT and its freeze stay untouched. If saved setup cannot restore published ratings, I complete the minimum Prudential assessment and independent approval needed for planning.
- Setup is capped at 15 minutes; if a dependency is still blocked, independent cases start anyway.
- One shared dataset and one connected plan-to-examination journey.
- Priority order when time is short: examination scope approval, information requests, thematic reviews, examination closure.
- Changes are saved after every feature group.
- The last 25 minutes are kept for targeted regression, reporting and reconciling database change numbers.
- Target 150 minutes, maximum 180. No pause for approval between feature groups; the seven passed cases are not restarted.

## Technical details

- Fixtures: reuse `.lovable/reviews/**` SQL packs and `scripts/` fixture captures; accounts via the draft auth admin route plus role grants made as the test super administrator.
- Likely touch points: `SupervisoryPlanTab.tsx`, `prudentialGovernedOps.ts`, `supervisoryPlanRefusal.ts`, thematic review pages, examination pages and closure routine; new migrations numbered after checking the latest number in the main project first (0212 is not assumed free), with rollback SQL under `.lovable/reviews/`.
- Evidence under `.lovable/reviews/m12-m13-2026-12-22/`; draft and main results reported separately.
