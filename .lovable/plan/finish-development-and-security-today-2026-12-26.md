# Finish development and security today

Your messages of 07:26 and 07:33 are the scope. No new decisions are needed before work starts. The app is not published. Database corrections and repaired background services do take effect immediately, because the published site shares this development database.

## What this morning's live checks showed

| Check | Result |
|---|---|
| Today's work saved to version history | Yes, everything is saved |
| 100+ background commands locked today | No screen, access rule or automatic step found that newly depends on a locked command. Jobs run by the database itself all succeeded. Still to be proved on screen |
| Closed emails (1,779 in total) | Every record is kept, and every recipient already had the same notice inside the app. None are waiting to be sent |
| Scheduled jobs | **13 of about 45 are refused each time they run.** The same refusals appear every hour before today's changes, so today's work did not cause them |
| Payment verification screen | It still calls an institution-creation command that signed-in users cannot run. The failure is hidden. This also predates today |

The refused jobs cover licence expiry reminders, overdue returns, information-request deadlines, complaint escalation, complaint-reply reminders, conduct monitoring and its review reminders, daily rule checks, daily risk recalculation, failed-notice recovery, the older notice queue, complaint file clean-up, and a duplicate Fit & Proper check whose other copy works.

## Order of work

### 1. Regression and scheduled jobs (first)
- Check on screen, with test logins: annual plan creation, inspection list and schedule, licensing and payments, complaint tracking, registration, sign-in, and ordinary staff and institution access. Test both the allowed and the refused person.
- Repair the 13 refused jobs using the secure method the working jobs already use, and drop the duplicate.
- Verify each repaired job by its result, not only by its start: the work it did, the right recipients, and no duplicates when it runs twice.
- **Before each job restarts, list every outstanding obligation and mandatory notice it missed.** Nothing is silently dropped. The list is reconciled separately by type, age and whether it is still required. Outstanding items stay visible as due, and any overdue email goes out only in small controlled batches. Test recipients stay blocked.
- Bring you the list of old notices that still need to go to real people before any of those emails is sent.
- Repair payment verification so institution creation runs through the authorised server process. It still requires licensing approval and full Finance verification, in whichever order they finish.
- Record the email reconciliation by notice type and date.

### 2. Your security decisions
- **AML/CFT labels:** add the two labels only where they match the permission the server really checks. If one does not match, I leave it off and tell you.
- **Registration:** give one neutral answer for new and existing addresses, on screen and from the server. An existing user gets sign-in and password recovery help by email only. Withdraw the public address-check command.
- **Lockout:** keep five attempts and 15 minutes, and add:
  - a limit on wrong attempts from one source across all accounts;
  - a robot check after repeated failures, using the existing check in Settings;
  - no repeat lockouts caused by the same source once a lock ends;
  - password reset as the immediate way back in;
  - the same rules for password reset, email codes and password confirmation;
  - protection at the sign-in service itself, so calling it directly gains nothing. Any part that needs a setting or key only you can supply is brought to you.
- **Set-up emails:** require the right to create the account and give its role. Tie each email to a recorded account creation or recovery, prevent duplicates and excess, and audit every attempt. Confirm that links expire and work once.
- **Emergency recovery:** stays off, and goes on the production checklist.
- Close the remaining scan findings, then run fresh quick and deep scans.
- **AML/CFT portfolio correction:** diagnosed and prepared separately, then brought to you. The freeze stays.

### 3. Quality checks
- Resolve the two failing tests without weakening them.
- Update vulnerable packages and run the full tests after each group.
- Complete code-quality, automated-build and database checks without raising any allowed limit.

### 4. Functional gaps and joined-up journeys
- Work through the open defects in all 19 modules. Recheck each one first, because several are already fixed.
- Run the full journeys: registration to licence, renewal and variation, returns, complaints, inspection to enforcement, Fit & Proper, and supervision outside AML/CFT.
- Mark results as automated, checked by me, or awaiting your team. I will not mark independent testing as passed.

### 5. Production installation package
- Build the complete structure and approved settings, independent of this environment, with no test accounts, institutions, payments or records.
- Install with notices, scheduled jobs and payments off. Job addresses currently point at this database, so they become an installation setting.
- Rehearse on an empty isolated database and compare the result with this one.
- Include a controlled transfer process for records you approve, the set-up steps, scheduled jobs and the emergency recovery check.

### 6. Monday's testing guide (alongside)
- Start with Modules 01, 05, 10, 12, 13, 14 and 15, then finish all 369 cases with steps, logins, sample values and expected results.

## Checkpoints
First report after 30 minutes, with the time left for each unfinished section and a clear yes or no on whether today's development target is still achievable. Further reports follow each section. Changes and evidence are saved after every step, and the task list is updated first.

## Limits you should know
- Request limits are custom-built, because the platform has no standard feature for them. They reduce abuse but do not replace network-level protection.
- The sign-in service has its own direct address, which may bypass the app's lockout. It is recorded as a **production security blocker** until it is tested, corrected and independently assessed. The custom lockout alone will not close it, and I cannot provide the independent assessment myself.
- These cannot be closed today: independent testing, commissioning the production database, the backup restore test, the performance test, AI Investment fees, the undeclared Fit & Proper requirements, and AML/CFT.

## Technical details
- Changes are additive and go through migrations 0412 onwards. Nothing is dropped and no existing migration is edited.
- Jobs 1, 2, 4, 6, 8, 10, 16, 17, 18, 36 move to `worker_kick`; 7 is unscheduled in favour of 44. Their functions, and those behind 52 and 53, move to `requireWorkerInvocationAsync`.
- `check_primary_user_email_exists` loses public execution; `register-pre-licensee` returns one response shape and does not reveal existence through timing or status.
- Lockout changes go in `auth_lockout_*` and `secure-sign-in`; per-source state is stored hashed.
- Payment follow-up: `PaymentVerificationDialog` calls the revoked `provision_application_entity`.
- `notification_worker_kick` contains this environment's address and must be parameterised for installation.
- Tests are added for each new access, lockout, registration and email rule.
