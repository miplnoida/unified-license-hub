# Final execution: close the 100 checks and prepare the release decision

This is your own schedule turned into a work order, not a new planning cycle. Work starts when you approve.

## Where it stands

- Everything from the last session is saved, including the results and evidence that I had listed as unsaved. The restart point is `c1736ddea`.
- Scenarios: 20 of 28. Regression: 28 of 63 (12 need one step, 23 not completed). Supplementary: 0 of 6. Background checks: passed earlier, to be repeated.
- **New release blocker found today:** the app has moved on since this draft was created. It gained six database changes whose numbers (0324 to 0329) clash with this draft's.
- Two rules were changed on both sides: final approval of an application, and the licence suspension/revocation case view. Accepting now would either fail or undo the app's newer version.

## Order of work

1. **Close the 12 cases with one missing step.** File each result as it is shown.
2. **Batches 1 to 6 in your order**, starting with the examination from SP-2026-00010 (T13-02-A). Existing records and staff are reused, and each journey also covers refusals, reload and permissions.
3. **Supplementary checks and the three background checks.**
4. **Bring the app's six newer changes into this draft.** This changes the draft only. Both sides' behaviour is kept in the two shared rules.
5. **Retest what step 4 touches:** final approval, post-licence approval, suspension, the application queue and the three licences.
6. **Release checks once, on that final version.** Fix any blocker, then issue the report with ACCEPT or HOLD.

Read-only reviews and automated tests run alongside the screen work where they do not compete for memory.

## About the 120 minutes

I will work to your schedule but cannot promise that all 100 checks fit in it. If time or the platform stops me, finished results are saved and the next pending case is named. No case is marked PASS to meet the target.

## What will still need you

- **Staff impact:** this draft has no real staff data. You will get a read-only script to run on the app, and the recommendation stays HOLD until its results are reviewed.
- **AML/CFT:** compared read-only. Any confirmed security gap is reported as a blocker for your decision, not fixed.
- **T01-04-A** stays Partial: no non-AML policy type offers simulation together with approval and retirement on screen. It is outside the 63.

Nothing is accepted, merged into the app, published or deployed.
