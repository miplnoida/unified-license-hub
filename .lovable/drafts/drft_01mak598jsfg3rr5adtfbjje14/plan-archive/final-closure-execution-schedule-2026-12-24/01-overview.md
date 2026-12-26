# Final closure: execution schedule

This is your instruction turned into a run order, not a new analysis. The chat is in plan mode, so approving it is what allows changes.

## Where things stand

- Saved code, access changes and test scripts from the last session are in the draft's history. Some newer screenshots and scripts are still only in temporary storage and are saved first.
- Recorded: 64 of 100 (scenarios 22/28, regression 39/63, supplementary 3/6, background 0/3).
- Still to close: 36.
  - Shown working, waiting to be filed: T01-01-A, T01-05-A/C, T02-05-A/C, T04-01-A/C, T05-01-B, R-03, E-04.
  - Regression to finish: T01-01-C, T03-06-A/C, T04-04-A/C, T05-04-B, T06-01-B, T07-07-A, T10-02-B, T16-05-C, T17-03-A, T18-01-C, T18-02-B, T19-04-A/B/C.
  - Scenarios 10, 11, 12, 25, 26, 28. Supplementary D-08. Three background checks.

## Two findings from today's read-only checks

1. **The app now has seven newer database changes, not six.** The latest limits the country list signed-out visitors can read. It does not overlap this draft's rules. Two shared rules still changed on both sides: final approval and licence adverse matters.
2. **The returns assignment issue has a clear cause.** Giving a return to an officer only checks that the officer covers the regulator. Acting on it also needs the officer's role to reach that institution. The two tests disagree.
   - Fix: use the acting rule for assignment too, and list only officers who pass it.
   - An officer limited to assigned institutions can be given a return only when that institution is assigned to them. Nobody gains access.

## One order change

Phase 1 prepares and rehearses the combination with the app's seven changes. The update itself comes after the functional checks, because it only runs once my turn ends and may rebuild the records these checks use. The conflicts it finds bring the work back to this chat, where I finish it and run the release checks once on the final version.

## Limits stated now

- E-04 will be proven by the scheduled job's own code picking up a new overdue step and sending the notices itself. The deadline has to be moved back by hand in this draft, and the evidence will say so.
- T01-04-A stays Partial. It is outside the 100.
- The draft holds no real staff. The impact on real accounts needs a read-only script run on the live app by you, so ACCEPT cannot be recommended before that result.
- The 60–90 minutes is treated as a target. Completeness and safety come first.
