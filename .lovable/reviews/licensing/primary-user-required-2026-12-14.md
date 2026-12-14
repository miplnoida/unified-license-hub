# Pending Primary User after licence issue — 2026-12-14

Plan approved 2026-12-14 (with seven changes, then four adjustments). Built in the Entity360 draft.

## What changed

| Area | Change |
|---|---|
| Licence issue step (`approve-pre-licensee`) | Creates or converts no portal user. Reads `entity_primary_user_status_internal`; answers `web_user_created: false`, `primary_user_required`. Raises `license.primary_user_required` once per licence (idempotency suffix = licence id). Renewal branch untouched and raises nothing. A failed status read still runs certificate and supervisory steps, then answers an error so the queue retries. |
| Approval step (`perform-workflow-action`) | Never forwards an account email, password or setup link. |
| Retry worker | Comment only; `portal_access` task key kept. |
| Notification dispatcher | New recipient rule `regulator_permission_holders`; `license.primary_user_required` can be raised by the trusted server path only; route for the Web Users tab. |
| Database (migration `0114`) | `entity_primary_user_status` (+ internal), `notification_regulator_permission_holders`, event + in-app/email wording, route `licensee_web_users`. |
| Institution page | Opens the tab named in `?tab=`; unknown value keeps the first tab. |
| Web Users tab | Notice above the Primary User card with Create Primary User; create offer follows the server answer; loading or failed read = no button. |
| Licence page | Staff notice with a link to Web Users; note for applicant / pre-licensee viewers (approved wording, no lookup). |
| Approval dialog, Generate licence | "Primary User not yet created" with a link; no account detail or setup link shown. |
| Also in this draft (approved and checked separately earlier) | Entity 360 Web Users entry and left-list scrolling. The entry reuses the same tab, so it shows the new notice. Ships when the draft is accepted. |

Fallback role, exactly: accounts holding the `admin` role (`notification_recipients_for_role('admin')`) whose `profiles.regulator_id` is the licence's regulator. Used only when no attached staff member holds `user_management.create`.

## Differences from the approved plan

- The "no permission holder, administrators used" case is recorded in the notification dispatch log (`permission_holders_empty_fallback_regulator_admins`), where the existing no-recipient record lives, not on the queue row.
- The status routine applies start and end dates to links and memberships (as instructed). `create-web-user` checks only "active" for links and the end date for memberships, so for a link with a future start or a past end the screen can offer Create Primary User and the server still decides.
- Licensee Web Users (`ManageWebUsers.tsx`) still infers the Primary User from account labels; not part of this change.

## Checks

| Check | How | Result |
|---|---|---|
| Rule and screen tests | 41 automated tests (5 files) | Pass |
| Status routine: both stores, expired link, expired membership, refusals identical | `verify-primary-user-required.sql` (rolled back) | Pass — output in `verify-primary-user-required.out.txt` |
| Recipients: same-regulator holder only; other regulators, unattached admin and unattached break-glass absent; fallback = exactly the regulator's `admin` account; empty regulator = nobody | Same script | Pass |
| One queue row per licence after three attempts | Same script | Pass |
| Step 0 setup | Demo administrator given the Super Administrator role row; two officers of one regulator added (draft only) | Done |
| `?tab=web-users` opens Web Users; unknown value keeps default | Browser, draft, as the demo administrator | Pass |
| Notice + Create Primary User on Web Users (institution page and Entity 360) | Browser | Pass |
| Step 2 — create Primary User from Web Users (`marcia.joseph@qa.olras.invalid`); notice disappears; stays gone after reload | Browser | Pass |
| Step 2 — Primary User signs in through the one-time link and sees post-licence menus | — | **Unverified**: the draft keeps no record of the setup email for a test address, so there was no link to read; nothing was added to store one. |
| Step 1 — issue a licence to a pre-licensee applicant (applicant unchanged, officer notified, Licence page notice) | — | **Unverified in the browser**: the full registration → application → payment → multi-step approval journey was not run. |
| Step 3 — retry the queue, no second notification | — | **Unverified in the browser** (single-row behaviour shown at database level only). |
| Step 4 — renewal raises nothing | — | **Unverified in the browser** (covered by a source-level test only). |
| Notice on the Licence page, approval dialog, Generate licence message, applicant note | — | **Unverified in the browser** (need an issued licence in the draft). |

After the check, the test Primary User's access in the draft was ended so the institution shows the notice again.

## Rollback

1. Run `rollback-primary-user-required-2026-12-14.sql`.
2. Redeploy the previous versions of these functions, from commit `05d0a3cc7`:
   - `approve-pre-licensee`
   - `perform-workflow-action`
   - `dispatch-notification-event`
   - `licensing-provisioning-worker`
3. Revert the screen changes with the same commit.

## Follow-up (separate, not built)

Read-only staff list of institutions without a Primary User.

## Follow-up 2026-12-14 (second round) — stopped early at the owner's request

How each check was done: **screen** = normal browser journey, **read-only** = database read, **direct** = run directly, not through a screen.

### Changes in this round
- `create-web-user` now decides "a Primary User exists" only from `entity_primary_user_status_internal` (`primaryUserRule.ts` no longer counts rows; unreadable status refuses, no account created).
- Licensee Web Users (`ManageWebUsers.tsx`) offers "Primary User" only on an explicit server "missing" (`primaryUserChoice`); loading / failed read / existing holder disable it.
- Defect found by the journey and fixed: the approval result dialog (with "Primary User not yet created") was never drawn after a final approval, because the completed-workflow view returned before it. It is now drawn on that view too (`WorkflowPanel.tsx`). **Not re-checked in the browser** — it needs a second licence issue.
- Draft data only: master lists snapshot applied (registration country lists were empty); QA code capture switched on; the two officers given the Licensing Officer role and the step-matching role row; a regulator administrator added (`db/snapshots/06-primary-user-journey-staff.sql`).

### Results
| Check | How | Result |
|---|---|---|
| Create Primary User on the ended-user institution, before any code change | screen | Accepted (`dwight.charles@qa.olras.invalid`); notice gone |
| Second Primary User while one is current, after the change | direct (negative test) | Refused `PRIMARY_USER_EXISTS`, no account created |
| Sector / sub-sector / category, form (published), fee EC$ 500, two-step workflow (published), registration workflow | screen | Created under QA-B1 Regulator |
| Applicant registration (6 steps, code from this draft's QA capture), staff approval | screen | REG-2026-000002 approved by officer one |
| Application: form, review, offline payment with proof, submit | screen | APP-2026-000001 submitted |
| Finance verification | screen (administrator) | Verified |
| Step 1 approve (officer one), final approval (officer two) | screen | LIC-2026-000001 issued |
| Applicant unchanged | read-only, before/after files | Identical (`applicant_before.txt` / `applicant_after.txt`) |
| Notification queued once | read-only | 1 row, key ends with the licence id, status pending |
| Notice on Licence detail, link opens Web Users tab | screen (officer two) | Pass |
| Applicant note on their licence page, no staff notice, menu still pre-licence | screen (applicant) | Pass |
| Queue retry adds nothing | direct (worker run twice) | Pass: `portal_access` succeeded, counts identical (`retry_before.txt` / `retry_after.txt`). Certificate task failed: the draft has no signature image file |
| QA Primary User created, Reset Password ("QA identity: no email sent"), sign-in with the temporary password, forced change | screen | Pass |
| Post-licence menus for the Primary User | screen | My Institution, My Returns, Post-Licensing, Information Requests, Supervisory Actions, Reporting Dashboard present |

### Unverified
- Approval dialog notice in the browser (defect fixed after the only final approval of this round).
- Generate licence message: the button is offered only when a licence was not generated at approval; that state did not occur.
- Renewal raises nothing: not started.
- "Administrators told instead" log entry: the notification is still queued. It is written by `dispatch-notification-event` to `notification_dispatch_log` (`error = 'permission_holders_empty_fallback_regulator_admins'`, same event and institution). Dispatch is held because this draft can reach the real email provider; read-only, `notification_regulator_permission_holders` for the licence's regulator returns exactly the regulator administrator with basis `regulator_admin_fallback`.
- Expired-but-active link against the deployed function (covered by the rule test and the earlier rolled-back server check S2 only).
- Licensee Web Users screen change in the browser.
- Full test suite and type check: not run. Related suites pass (see below).
- REG-2026-000001 (first registration) stays pending: it was submitted before a registration workflow existed and has no screen to start one.

### Rollback addition
Redeploy `create-web-user` from commit `adfc06f24` together with the four functions listed above.

## Dispatch of the one queued notification (owner approved "Yes, dispatch it once", 2026-12-14 07:54 UTC)

- The queue held 44 waiting rows (14 not QA-origin). The queue worker was **not** run, because it would have dispatched all of them. Only row `dd01c481-acc5-43cb-b254-64f9595d6093` was dispatched, with the same request the worker builds, then marked dispatched as the worker does. Before/after counts: `dispatch_queue_before.txt` / `dispatch_queue_after.txt` (pending 44 -> 43, dispatched 0 -> 1).
- Answer: `{"ok":true,"sent":1,"skipped":1,"failed":0,"recipients":1}` (`dispatch_response.json`).
- "Administrators told instead" entry: table `notification_dispatch_log`, id `539e158d-fb88-469b-8ec5-e71069678468`, status `skipped`, `error = permission_holders_empty_fallback_regulator_admins`, `error_details = {module: user_management, action: create, regulator_id: 7ddec9a7-..., fallback_recipient_count: 1}` (`dispatch_log.txt`).
- In-app notice: delivered to the regulator administrator (`ef0de6d0-...`, notification `bb08db36-...`).
- Email: **not sent to the provider** — the recipient is a registered QA identity, so the dispatcher recorded `skipped / qa_suppressed` (`300ce655-...`, no provider message id, `sent_to_provider_at` empty). The provider request anticipated in the question did not happen.
- Not checked in the browser: the regulator administrator opening the notice from the bell.

## Full test suite and type check (2026-12-14 07:55 UTC, after commit 5eba2042c)

- Type check (`tsgo -b --noEmit`): exit 0, no errors.
- Full suite: 339 files, 2837 tests — 2826 passed, **11 failed in 5 files**. None is in a file changed for the Primary User work; none was altered or silenced.
  - `batch1FormBuilderAuth.test.tsx` (7) — failing before this work (reported 2026-12-11).
  - `batch1FoundationGuards.test.tsx` (1) — Master Configuration: a new sector is saved with the remembered regulator.
  - `csvSafe.test.ts` (1) — flags `src/lib/fileReview.ts` (file-review change of 2026-12-11) because it names the CSV file type.
  - `rbac/actionCoverage.test.ts` (1) — 10 unlabelled action sites: payment step (3), `LicenseePaymentPanel`, `OfflinePaymentDialog`, `FileReviewActions` (3), `ForgotPassword`, `WorkflowList` "Show all regulators".
  - `rbac/catalogueIntegrity.test.ts` (1) — `prudential_supervision.approve` is referenced but not in the catalogue.
- Related suites for this change: 4 files, 42 tests, all passed.

## Closing checks (2026-12-14 08:30-08:45 UTC, plan "closing checks before acceptance")

Supporting files: `evidence-2026-12-14/`.

### Second licence issue (browser, normal screens)
- Settings -> License Expiry: rule added for Money Services, custom period, validity 1 day, grace 0 days (saved; existing rule kept).
- REG-2026-000003 Vieux Fort Remittance Services Ltd (`marcus.felix@qa.olras.invalid`) registered, approved by officer one; APP-2026-000002 filed, offline payment EC$ 500 verified by the draft administrator, approved by officer one then officer two.
- Final approval answer: `web_user_created: false`, `primary_user_required: true`, no account fields. Licence LIC-2026-000002 (`9baa3e54-...`), institution `71b56912-...`.
- **Approval result dialog: PASS.** "Application Approved" shows "Primary User not yet created" with the notice text; "Open Web Users" opens `/admin/licensees/71b56912-...?tab=web-users` with the notice (`approval_dialog_notice.png`).
- Applicant unchanged (`applicant_before.txt` = `applicant_after.txt`). Exactly one new `license.primary_user_required` queue row (`0ca01539-...`); no auth user, profile, link or membership added (`counts_before.txt` / `counts_after.txt`).

### DEFECT found (pre-existing, not fixed): sector validity rule is not applied to a new licence
- LIC-2026-000002 was issued valid 2026-12-14 -> 2027-12-14 (365 days) although the Money Services rule says 1 day.
- Cause read from `provision_application_entity` (non-renewal path): it reads `period_days` from the top level of the `license_expiry` setting, which the settings screen always saves as `default: null` plus `rules`; the sector/sub-sector/category rules are consulted only on the renewal path and by `license_lifecycle_policy`. So every new licence gets 365 days whatever the screen says.
- Not changed here: it needs a database change outside this item. No licence date was edited.
- Consequence: there is no screen that makes a new licence short-lived, so a retry on 15 Dec will not make LIC-2026-000002 renewable.

### Second dispatch (owner conditions: this row only, recipients listed first, reserved addresses only, QA hold accepted)
- Recipients listed before dispatch: `draft-regulator-admin@qa.olras.invalid` only (`regulator_admin_fallback`).
- Request to `dispatch-notification-event` for queue row `0ca01539-...` only; answer `{"ok":true,"sent":1,"skipped":1,"failed":0,"recipients":1}` (`dispatch2_response.json`). Log rows in `dispatch2_log.txt`: fallback entry `permission_holders_empty_fallback_regulator_admins`, in-app `delivered`, email `skipped / qa_suppressed` (no provider message id).
- The dispatch function does not set the queue row's status (only the queue worker does), so a manual write was unavoidable. Exact statement (`dispatch2_mark.sql`), 1 row updated:
  `update notification_event_queue set status='dispatched', dispatched_at=now(), claimed_at=null, claimed_by=null where id='0ca01539-25af-4c84-be81-62c546355bc4' and status='pending';`
- The first dispatch (row `dd01c481-...`) was marked the same way, with the same columns and that row's id; the literal text of that earlier statement was not kept.
- Queue before/after: pending 53 -> 52, dispatched 1 -> 2. (Pending rose from 43 to 53 during the second journey: registration, application, payment and approval events queued by the normal screens. None was dispatched.)

### Bell notification and link
- Signed in as the regulator administrator: bell showed "Notifications, 2 unread"; the item "Primary User required: Vieux Fort Remittance Services Ltd" opened `/admin/licensees/71b56912-...?tab=web-users` (`bell_item.png`). **PASS for the bell item and its address.**
- **The page then showed "Access Denied".** The institution page requires the `license_management` module; this fallback administrator holds the legacy `admin` role and no security role. FOR OWNER DECISION: a fallback recipient is by definition someone without `user_management.create`, and may also lack access to the institution page, so the notification can point them at a page they cannot open.
- The same address opened the Web Users tab with the notice for officer two (from the approval dialog) and for the draft administrator.

### Renewal raises nothing: UNVERIFIED in the browser
- Primary User `curtis.alexander@qa.olras.invalid` created from the Web Users notice, staff temporary password (QA: no email), forced change, signed in; post-licence menus shown.
- New Post-Licence request: licence selectable, but "No post-licence services are configured for this licence scope yet", and the licence is inside its validity.
- Renewal offer rule (read from `src/lib/licenseValidity.ts`): it follows the **dates** (today later than valid-until plus grace days) and, only when grace is 0, also a stored status of `expired`. With no expiry sweep in this draft the status will not change by itself, so the dates decide.
- Covering test: `src/test/security/accountProvisioningStamps.test.ts`, "raises the staff notice once per licence, and never on the renewal branch". This is a **source check** (it reads the function's code), not a behaviour test.

### Generate licence message: unverified in the browser, covered by a test
- `src/test/primaryUserRequired.test.tsx`, "Generate licence result (Approved Licensees)" (4 tests) on `generatedLicenceWarning` in `src/lib/institutionPrimaryUser.ts`, which the screen now uses.

### The 11 failing tests: same result before this draft
`package.json` and the lockfile are identical between `05d0a3cc7` and this draft. The five files were run on an export of `05d0a3cc7` in a temporary folder.

| Test | On 05d0a3cc7 | Now | Verdict |
|---|---|---|---|
| Form Builder save / minimum field (7) | fail | fail | pre-existing |
| Master Configuration - explicit regulator (1) | fail | fail | pre-existing |
| Spreadsheet export safety (1, `src/lib/fileReview.ts`) | fail | fail | pre-existing |
| Action coverage (1, the same 10 sites) | fail | fail | pre-existing |
| Permission catalogue (1, `prudential_supervision.approve`) | fail | fail | pre-existing |

None is caused by this draft; none was changed, skipped or re-baselined. They remain a separate open item.

### Nothing scheduled runs the queue in this draft
- Scheduled job list is empty; the queue table has no trigger that starts the worker; no screen or function invokes `notification-event-queue-worker`.

### Other observation
- My Licences shows dates as 12/14/2026 instead of 2026-12-14 (date-format rule); not changed here.

### Draft data left in place
- Money Services expiry rule (1 day / 0 days), REG-2026-000003, APP-2026-000002, LIC-2026-000002, Primary User Curtis Alexander. None of it moves to the app.

### Full suite and type check after the closing checks (2026-12-14 08:42 UTC)
- Type check: exit 0.
- Suite: 2,830 of 2,841 passed; the same 11 pre-existing failures in the same 5 files; 4 new tests (Generate licence result) pass.
