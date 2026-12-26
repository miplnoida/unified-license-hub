# Finish staff–sector responsibilities from the saved checkpoint

This continues the plan you already approved. The approved rules do not change. Approving it starts execution, with no further planning step.

## Where we stand

- Progress is saved in this draft's history (saved 24 Dec, 06:13 UTC, reference `92c11fb48`). About 15 of the 300 minutes are used, going by the save times.
- The eight automated tests and eight rollback-only rule checks passed and are kept. No current build result is on record, so I check that first.
- None of the 28 / 63 / 6 cases is formally closed yet. Evidence so far:

| New scenarios | State |
|---|---|
| 1, 2, 3, 7 | Shown in the browser; evidence to be filed and closed |
| 9, 10, 11, 12, 21, 25 | Partly shown; browser or saved-record part still needed |
| 4, 5, 6, 8, 13–20, 22–24, 26–28 | Not tested |
| 63 regression cases, 6 supplementary cases | Not run in this draft |

## Gaps already confirmed

- The three example applications are unsubmitted, and their applicant is one of the officers. They cannot prove independent processing, so proper institution applicants and separate officers, supervisor and approver are needed.
- Fit & Proper still falls back to an officer's home regulator after their responsibility ends. This breaks your ended-responsibility rule.
- 95 server operations that touch applications do not refer to the new sector check. Some are applicant-only or internal, so each is classified, and any real gap is closed.
- The invented officers and their test sign-ins are in this draft's automatic example data. That data is not applied to the live app, but it would be copied into every new draft, so it will be moved out.
- Step approvers are chosen by role or named user only. The approval action already refuses an officer outside the sector, but the available choices and tasks must agree with it.
