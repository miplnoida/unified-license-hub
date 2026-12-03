# Consolidated approval package v12 (3 Dec 2026) - nothing here is applied

Each group can be approved on its own. Exact text exists where a file is named; otherwise it is written and added here before the group is applied, with self-test and rollback.

| Group | What it changes | Impact on people today | Exact text | Rollback |
|---|---|---|---|---|
| S7 | Narrows who can read other people's profile details | Staff and institution lists that show names change; needs the screen reader list in `s7-final.md` completed | outstanding | corrected by a new change; never widened beyond today |
| E | All-regulators cover in the shared scope rules | 45 active staff without a regulator lose institution records until a regulator is assigned by a person | `sql/v11/item-e-all-regulators-shared-scope.PREPARED-NOT-APPLIED.sql` | saved `*.before.sql` texts |
| A-on | Switching the second sign-in check on for genuine accounts | Those accounts must enter an emailed code per session | settings change per account, after the QA test in the checklist | switch off per account (guarded, 0061) |
| R | Remaining routine sweep: 15 screen-called and 79 helper-checked candidates, 323 read-only | none expected for closures of unused routines; each needs its caller check confirmed first | per routine after review (`ev-e4-32/routine-sweep-candidates.json`) | re-grant only to the trusted backend |
| W-DB | 14 warnings located in data rules: self-approved documents, membership self-grant, forced complaint escalation by viewers, address links out of scope (4), skipped information requests, forged attachment author, self-accepted AI insights, review-access probe, committee votes after deactivation (2), return comments after membership ends | tightens writes/reads to the record's own authority | outstanding | corrected by a new change |
| W-FN | 34 warnings in backend functions (scope checks on licence actions, report schedules, sufficiency, assessments, acknowledgement, screening ingest, workflow notification overrides, test-email recipients, enumeration and rate-limit leaks) | no data-rule change; function behaviour for out-of-scope callers becomes a refusal | code only - can proceed without database approval | redeploy previous version |
| W-DYN | 9 owner-rights configuration routines that build commands | none; same results | outstanding | previous text saved before change |
| W-CFG / W-ST | Configuration tables readable by any signed-in account; registration upload rule | applicant forms must keep the lists they read | outstanding | corrected by a new change |
| v7 3-7 | As listed in `consolidated-approval-v7.md` | unchanged | in v7 | in v7 |
