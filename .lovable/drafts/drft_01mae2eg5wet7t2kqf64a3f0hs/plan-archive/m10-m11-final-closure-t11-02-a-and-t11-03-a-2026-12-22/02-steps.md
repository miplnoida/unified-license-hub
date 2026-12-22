# Steps

## 1. T11-02-A — excluded factor's questions become Not Applicable (10 min)
- Confirm where question scope is decided, then make it follow the materiality outcome of the pinned configuration.
- A question tied only to an excluded risk factor shows Not Applicable, is left out of mandatory checks and of scoring.
- A question shared with an applicable factor stays in scope. Answers already given are kept, not deleted.
- When the fact changes back, the question returns to scope with its earlier answer.
- Screen check on the existing assessment: 3% → Not Applicable, 8% → in scope again, same after reload and for the reviewing officer.

## 2. T11-03-A — fact provenance and evidence (10 min)
- A source-bound fact needs a valid source reference, a source version and a linked evidence document; the server refuses it otherwise.
- A manual fact is accepted only when the approved configuration allows it, and records the officer, reason and time.
- Refusals checked on screen and by direct request: missing source, invalid reference, another institution's evidence.
- Link a real QA evidence document on the existing assessment (package 1.6, cross-border fact) and confirm it persists after reload and for the reviewer.

## 3. Review submission and supervisory action (10 min)
- The "Submit for supervisory review" button at the top of an assessment opens the governed review round (DEF-M11-10).
- Screen check: submit from the header, a different officer approves, saved status is correct, with no return-and-resubmit.
- Regulator reviews the existing institution response on SA-M1011-001; the institution user then sees its own response history and evidence.
- Recheck that internal notes, unissued actions and the other institution's action stay hidden.

## 4. Regression and closure (15 min)
- Add rule tests for steps 1–3 and for the two copy fixes from the last run; extend the verification script.
- Run the related automated tests, build and type check.
- Update the functional tracker, reissue the certification workbook and the consolidated 45-case report.
- Recheck numbering of new structure changes against the app.
- Save everything to this draft's history and give one concise final report: passed cases, remaining blockers, structure changes, build results, merge readiness.
