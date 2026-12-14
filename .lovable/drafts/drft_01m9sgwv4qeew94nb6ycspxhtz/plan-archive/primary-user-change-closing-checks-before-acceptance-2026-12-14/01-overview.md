# Primary User change: closing checks before acceptance

## Answers already confirmed (read this turn or earlier in this draft)

**1. Create Primary User on the institution whose test Primary User was ended**

| When | Result |
|---|---|
| Before the rule change | Accepted. `dwight.charles@qa.olras.invalid` was created as Primary User, the "no Primary User" notice disappeared and the user was listed. So the old check and the notice agreed here; the mismatch was only possible for an expired-but-still-active link. |
| After the rule change (same institution, second attempt, negative request as the draft administrator) | Refused with `PRIMARY_USER_EXISTS` ("This institution already has a Primary User…"); no account or profile was created. |

**4. Nothing scheduled will run the queue over the remaining 43 notifications**

- This draft has no scheduled jobs at all (the job list is empty).
- The queue table has no trigger that starts the worker (only the "touch" and QA-origin triggers).
- No screen or other function calls the queue worker; it is only started by a schedule, which this draft does not have.
- Current queue: 43 waiting, 1 dispatched. The plan below never runs the queue worker; any new notification from the second licence is dispatched individually, as last time.

**3. Generate licence message**

No test covers it today. The plan adds one (step 4) so it may stay unverified in the browser.

## Steps

### Step 1 - Short licence validity, then the second licence issue (browser, normal screens only)
- First, in Settings -> License Expiry (the screen exists; it sets validity days and grace days per sector), add a rule for the Money Services sector with the shortest validity the screen accepts (1 day) and a grace period of 0 days. This is done before the second issue so the new licence is short-lived from the start. No issued licence's dates are ever changed in the database.
- Register a new pre-licence applicant through the registration screens, approve the registration as officer one, file and pay the application (offline payment, verified by the draft administrator), approve as officer one then officer two.
- Check after the final approval: the approval result dialog shows the "Primary User required" notice with the Open Web Users link (the fix from last round).
- Check before/after: applicant unchanged, exactly one new `license.primary_user_required` notification queued, and the new licence carries the short validity.

### Step 2 - Second dispatch, bell notification and its link
- Same conditions as the first dispatch: this row only; list the resolved recipients first and continue only if every address is a reserved `@qa.olras.invalid` one (otherwise stop and ask); the QA hold on email is accepted.
- The dispatch function sets the row's status. If it does not and a manual write to the queue row is unavoidable, the exact statement is recorded in the evidence. (Last round the row was marked by hand; that statement will be added to the evidence too.)
- Sign in as the draft regulator administrator, open the bell, open the notification, follow its link, and confirm it lands on the institution's Web Users tab with the notice shown.

### Step 3 - Renewal raises nothing
- Create the Primary User for the new institution, set a staff temporary password (QA rule, no email), sign in, and try to start a renewal through the post-licence screens.
- If the renewal is offered and can be filed and processed through the screens: check that no `license.primary_user_required` notification is added and no account is created or changed.
- If it is not offered because the licence has not yet passed its validity and grace period (even the shortest validity ends tomorrow, not today): report "renewal raises nothing" as unverified in the browser. The covering test is `src/test/security/accountProvisioningStamps.test.ts`, "raises the staff notice once per licence, and never on the renewal branch". The evidence states plainly that this is a source check (it reads the function code), not a behaviour test.
- The 1-day licence is kept as issued, so the renewal can be retried in this draft on 15 Dec if you ask. No expiry sweep runs in this draft, so the evidence notes whether the renewal offer follows the licence dates or the stored licence status (read from the renewal screen and its server check, and from what the screen shows today).
- No dates are edited and no API is used to force the renewal.

### Step 4 - Test for the Generate licence message
- Add a test (in `src/test/primaryUserRequired.test.tsx`) that the Approved Licensees "Generate licence" result shows the Primary User warning with the Open Web Users action only when the server answers `primary_user_required: true`, and nothing extra otherwise. To make this a behaviour test rather than a source check, move the small decision into a function in `src/lib/institutionPrimaryUser.ts` and have the screen use it.

### Step 5 - The 11 failing tests: split by cause
- `package.json` and the lockfile are unchanged between `05d0a3cc7` and now (checked this turn: no difference), so both runs use the same dependencies. This is re-checked at run time and stated next to the results.
- Export commit `05d0a3cc7` to a temporary folder outside the project (no branch switch, project untouched), link dependencies, and run the same 5 files there.
- Report this table, filled from the actual results:

| Test | On 05d0a3cc7 | Now | Verdict |
|---|---|---|---|
| Form Builder save / minimum field (7) | ? | fail | |
| Master Configuration - explicit regulator (1) | ? | fail | |
| Spreadsheet export safety (1) | ? | fail | |
| Action coverage (1, 10 sites) | ? | fail | |
| Permission catalogue (1) | ? | fail | |

- Failing there too: listed as a separate pre-existing item, not fixed here.
- Passing there, failing now: fixed in this draft before acceptance:
  - **Action coverage**: for each unlabelled site introduced by this draft, read which permission the server command behind it enforces, then use `PermissionGate` where the control must be hidden and the matching `data-rbac` label otherwise. Where no single enforced permission exists (for example file Preview/Download, which follow the access of the record they belong to), or the screen and server disagree, record it as a defect in the evidence instead of inventing a label.
  - **Export safety**: correct the cause in `src/lib/fileReview.ts` (it is flagged for naming the CSV type without the formula-safe writer); the test itself is not changed.
  - Others: fix at the cause only if this draft introduced them.
- No test is weakened, skipped or re-baselined.
- Any draft-caused failure that is logged as a defect instead of fixed (for example the file Preview/Download labels) is listed in a separate "For your decision before acceptance" table with the site, why no label was applied and the options. It stays counted as failing, not resolved, and the suite result is reported with it still red.

### Step 6 - Close out
- Re-run the full suite and type check; report counts.
- Update the evidence in `.lovable/reviews/licensing/primary-user-required-2026-12-14.md` (second issue, bell link, renewal, test split, schedule confirmation), `roadmap.md`, and commit.
- Anything not completed in the browser stays listed as unverified.

## Technical details
- Pre-draft run: `git archive 05d0a3cc7 | tar -x -C /tmp/pre-draft`, symlink `node_modules`, `vitest run` on the five files with `--maxWorkers=2`.
- Single dispatch: call `dispatch-notification-event` for the one queue id; the function sets the row status (Step 2 governs), and any unavoidable manual write is recorded with its exact statement; never invoke `notification-event-queue-worker` or `licensing-provisioning-worker` over the backlog.
- All data created stays in this draft; none of it moves to the app on acceptance. No database structure change is planned.
- Out of scope: Form Builder and other failures that prove pre-existing; the read-only list of institutions without a Primary User (separate follow-up).
