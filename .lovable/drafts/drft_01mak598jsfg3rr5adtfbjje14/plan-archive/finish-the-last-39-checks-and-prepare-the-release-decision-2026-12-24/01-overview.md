# Finish the last 39 checks and prepare the release decision

Restart from `checkpoint-2026-12-24d.md`. Everything from the last session is saved (`bb9d85a0c`). Recommendation today: **HOLD**, 61 of 100 checks passed.

## What the checks just confirmed

- **Returns gap, one main cause.** Reading, starting, filing and requesting changes to a return only ask "does this person have the returns right?", never "is this institution under their regulator?". Accepting, sending back, amendments and extensions already check the regulator. Assigning a return, the older queue, comparisons, summaries and currency changes do not.
- **A second returns gap, also High.** The older return approval command accepts the name of the person acting from whoever calls it, and does not confirm it is the signed-in person. Any signed-in user could call it directly in an approver's name. There are no older returns in this draft, so nothing was affected here.
- **Older compliance returns** have no regulator check either. The same fix covers them.
- **Documents.** Holding the view right in applications, complaints, returns or audit opens any uploaded file of the same regulator, whatever it was filed on. Your instruction settles this: the right must match the record the file belongs to.

## Order

1. Returns and documents fixes, with refusal tests.
2. The 11 checks missing one step, then the other 15 regression checks.
3. Scenarios 10, 11, 12, 19, 25, 26 and 28; R-03, D-08 and E-04; the three background checks.
4. Combine the app's six newer database changes with this draft.
5. Retest what the combination touches, including the affected parts of the three licensing journeys.
6. Release checks once, on the final version.
7. Workbook, tracker, defect register, architecture notes and the final report.

**One change to your order:** you listed combining the six changes in the first block. The update from the app only runs after my turn ends, and it may rebuild this draft's records. I therefore do it after the checks that need those records and before every release check. Work then continues from the update.

## Limits to know

- 75 to 90 minutes is tight for 39 checks plus the release work. If it runs over, results are saved and the exact restart point is given. No check is marked PASS to meet the time.
- This draft holds none of the app's real staff data. The staff impact part is therefore a read-only script for you to run on the app, and the draft stays on HOLD until its result is reviewed.
- T01-04-A stays Partial, outside the 100.
- Nothing is accepted, merged into the app, published or deployed.
