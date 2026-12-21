# Continue Modules 10-11 run from T10-02

This is the already approved run, resumed from its saved checkpoint. Nothing is restarted: no readiness check, no new example data, no new design. Approving this only switches me back to building so the run can continue.

## Starting point (from the saved checkpoint)

- Used so far: 29 minutes. Remaining: 3 hours 31 minutes, counted from the moment this is approved.
- Reused as they are: 20 institutions, 91 returns (88 accepted), the financial group, the payment operator and the 16 invented staff accounts.
- T10-01-B and T10-01-C stay PASS. T10-01-A is corrected to Partial until the new formula is proven on a newly submitted return through the normal screens.
- T10-02 is half built: the rating-component set-up screen and the weighted score are written but not yet opened in the browser.

## Order of work and timeboxes

| Step | Work | Time |
|---|---|---|
| 1 | Correct T10-01-A to Partial in the checkpoint | at once |
| 2 | Prudential T10-02 to T10-07 (18 cases) | 75 min |
| 3 | AML/CFT T11-01-A to T11-08-C (24 cases) | 100 min |
| 4 | Parked defects and T10-01-A closure | 20 min |
| 5 | App check, automated tests, saving, consolidated report | 16 min |

AML/CFT starts when its window opens, even if Prudential defects are still parked.

## How each feature is run

- Positive, refusal and persistence cases together, in the browser, as the invented staff accounts, reusing sessions, records and configuration.
- Independent groups run side by side where they do not touch the same records.
- Existing behaviour is checked first; code changes only where a demonstrated fault blocks the expected result.
- A fault with no real progress after 10-15 minutes is parked and noted, and the next group starts.
- The checkpoint is updated and work is saved after every feature group.

## Step 2 detail - T10-02 first

1. As the prudential supervisor, create rating components with unequal weights on the set-up screen; check refusals.
2. As the analyst, create an assessment for Windward Trust Bank from an accepted return, rate the components, compare the score with a hand calculation, submit.
3. Review and approve as two different people; confirm the maker cannot approve their own work; check the risk of record and that it survives reload and another user's view.
4. Then T10-03 to T10-07 in order.

## Limits that stay in force

- No weakening of validation, permissions, regulator separation, approval controls or calculation accuracy to obtain a PASS.
- AML/CFT work only inside this isolated draft; AML policy, access and gates are not changed. AML follow-up data is created only through the normal screens.
- Fit & Proper and unrelated modules untouched.
- No access to your app's data, no real emails, no outside service calls, nothing accepted or published.
- Structure changes made here reach your app only if this draft is later accepted.

## Deliverables at the end

- One consolidated report for all 45 cases: status, browser evidence, defects fixed, remaining blockers, structure changes, automated test results, and the note that verification in your app is still outstanding.
- Updated checkpoint, functional tracker and report workbook.
- If a platform limit stops the run early, the exact continuation point is saved in the checkpoint.

## Technical details

- Checkpoint: `.lovable/reviews/m10-m11-checkpoint.md`; roadmap entry in `roadmap.md`.
- Browser harness: `/tmp/browser/m1011` (rebuilt from the checkpoint if the sandbox was reset); fixture files stay in `/mnt/documents/.lovable/qa-fixtures/`.
- Targeted automated tests for changes 0157-0160 (run log visibility, threshold band validation, default start date, governed component save and score) and for every rule changed later in the run, placed beside the existing tests.
- New structure changes only through recorded migrations; unequal weights and every rounding mode for weighted-score regressions.
