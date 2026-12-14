# Make the pending Primary User step visible after a licence is issued

## Goal

Issuing a licence never creates or converts a portal user. When an institution has no current Primary User, staff are told once and see it on screen, and they create the Primary User from the admin panel as today.

## What was confirmed in the code

- `approve-pre-licensee/index.ts` (lines 161-279) creates or converts a Primary User from the applicant's email and returns `web_user_created`, `web_user_email`, `password_setup_url`, which the approval dialog in `WorkflowPanel.tsx` displays.
- The retry queue allows only the task keys `portal_access` and `license_certificate`.
- No recipient rule in `dispatch-notification-event` filters staff by permission; an unresolved recipient list is already recorded as `no_recipient_resolved`.
- `entity_link_current` and `entity_membership_current` exist; `entity_primary_user_status` does not.
- `LicenseeDetail.tsx` keeps its tab in local state (default `background`) and does not read `?tab=`.
- `WebUsersTab` is rendered by `/admin/licensees/:id`, and in this draft also by the Entity 360 Web Users entry (see "Also in this draft").

## Callers and tests that rely on automatic creation

| Place | Today | Change |
|---|---|---|
| `perform-workflow-action` (final approval) | Forwards `web_user_*`, `password_setup_url` | Forwards `primary_user_required`; old fields dropped |
| `WorkflowPanel.tsx` approval dialog | Shows created user's email and setup link | "Primary User not yet created" notice linking to the Web Users tab |
| `licensing-provisioning-worker`, `portal_access` task | Retries user creation | Key kept; the call only re-checks status and raises the notice once; comment updated |
| `ApprovedLicensees.tsx` "generate licence" | Reads `success`, `license_number` | Same, plus the notice when `primary_user_required` |
| `accountProvisioningStamps.test.ts` | Asserts Primary User stamping | Rewritten: asserts no account creation, no profile or role write |
| `authz_test.ts`, `index_test.ts` | Gate and source checks | Kept; new cases added |
| `PaymentVerificationDialog.tsx`; certification fixtures | Dialog ignores the answer; no fixture calls the function | No change |

## Changes

### 1. Licence issue step (`approve-pre-licensee`)

- Remove the applicant email lookup, `createUser`, the in-place conversion, portal-default seeding, the recovery link and `generatePassword`.
- Keep unchanged: gates, approved-status check, renewal branch, supervisory profile bootstrap, certificate generation and retry enqueue.
- Call the status routine after resolving licence and institution; a failed read answers an error so the queue retries.
- Answer `web_user_created: false` and `primary_user_required: <boolean>`.

### 2. One server routine for "has a Primary User"

`entity_primary_user_status(_entity_id uuid)` → `{ has_primary, primary_count, checked_at }`.

- True when an active primary link passes `entity_link_current` or an approved Primary membership passes `entity_membership_current` — the two stores `primaryUserRule.ts` reads. `profiles.user_type` is never consulted.
- Callable by staff covering the institution (`sec_actor_covers_entity`), Super Administrator and the backend; unknown and out-of-scope institutions are refused identically. No names or emails returned.
- An internal variant without the caller check serves the trusted server path only.

### 3. Staff notification `license.primary_user_required`

- Raised only from `approve-pre-licensee`, new-licence branch, when `has_primary` is false, via `notification_enqueue_event` with the licence id as idempotency suffix — one queue row per licence across approval, retry and "generate licence".
- New recipient rule `regulator_permission_holders` (`module`, `action`): internal staff attached to the licence's regulator holding `user_management.create`. The regulator comes from the stored licence, never the request.
- Break-glass accounts are excluded unless explicitly attached to that regulator.
- If the rule resolves nobody, it falls back to that regulator's administrators — accounts holding the `admin` role (`notification_recipients_for_role('admin')`) whose `profiles.regulator_id` is the licence's regulator — and records the no-recipient case on the queue row; if that is also empty the row is recorded as `no_recipient_resolved`. Nothing is dropped silently.
- Migration inserts the event configuration (in-app and email, action required) and both templates. Wording names the institution and licence number and links to `/admin/licensees/:id?tab=web-users`; no personal data, password or setup link.
- QA-origin stamping is unchanged (existing queue trigger).

### 4. Screens (staff only)

- `LicenseeDetail.tsx` opens the tab named in `?tab=` when it is one of its existing tabs; otherwise the default is unchanged.
- New shared `PrimaryUserRequiredNotice` and `usePrimaryUserStatus(entityId)` over the routine: missing (notice), present (nothing), read failed (error with Retry — never the "no Primary User" wording).
- Web Users tab: notice above `PrimaryUserCard` with the brief's text and the existing Create Primary User button behind `user_management.create`.
- Create-button offer follows the routine. A failed read still means no button, and `create-web-user` stays the authority that accepts or refuses.
- Licence detail (staff view): same notice linking to `/admin/licensees/:id?tab=web-users`.
- Notice refreshes after a Primary User is created.

### 5. Applicant licence page

Shown to any pre-licensee viewer of their own licence, with no lookup of institution users or memberships: "Your institution's portal users are managed by the regulator. Post-licence services are used through those accounts, not this one." Permissions unchanged.

## Not changed

`create-web-user`, `primaryUserRule.ts`, `trg_single_primary_membership`, the entity access request commands, `canUsePostLicenceServices`, `effectiveRole.ts`, `PRE_LICENSEE_ALLOWED_ROUTES`, renewal behaviour, password and QA-identity email rules, AML/FSRA/STR records and holds.

Earlier licences without a Primary User show the notice but get no backdated notification.

## Tests

- Function: the three issue cases (pre-licensee applicant, applicant with a profile, email with no account) — no account created, applicant profile and roles unchanged, `primary_user_required` true, one queue row; a repeat adds none; renewal queues nothing; failed status read answers an error.
- Recipient rule: same-regulator holders only; request-supplied recipients ignored; break-glass excluded unless attached; zero holders falls back to exactly the `admin`-role accounts of that regulator (other regulators' and unattached admins asserted absent) and is recorded.
- Screens: notice shown, hidden, read error; button hidden on failed read and without the create permission; `?tab=web-users` opens the tab, unknown value keeps the default.
- Routine: both stores, expired link, expired membership, out-of-scope caller refused.

## Records to update

- `supabase/functions/AGENTS.md`: licence issue never creates or converts portal users; a missing Primary User is raised as `license.primary_user_required` and shown on Web Users and Licence detail — so the regulator always decides who represents the institution.
- `src/lib/AGENTS.md` Web Users line: the create offer follows `entity_primary_user_status`; failed read means no button; `create-web-user` decides.
- Saved project note "Licensee Onboarding" (still says approval provisions a Primary User), and the known-issue note about the create offer being inferred from profile labels.
- `.lovable/reviews/licensing/`: rollback SQL, plus the previous versions to redeploy with it — `approve-pre-licensee`, `perform-workflow-action`, `dispatch-notification-event`, `licensing-provisioning-worker` — named by their pre-change commit.

## Verification

Browser only, in this draft, with `@qa.olras.invalid` addresses; notifications checked in the queue and in-app list; no real email is sent.

0. Setup as example data in this draft only: give the draft's demo administrator the Super Administrator row in `sec_user_roles`; create two officers of the same regulator so the approver differs from the filer; add the sector, form, workflow and applicant needed to issue a licence. Your app is not touched.
1. Issue a licence to a pre-licensee applicant: applicant unchanged, officer notified, Web Users and Licence detail show the notice, the link opens the Web Users tab.
2. Create the Primary User from Web Users: notice disappears. For verification only, the one-time link is read from this draft's queued setup email record (never delivered) and opened in the browser; the Primary User sets a password, signs in and sees post-licence menus. No field, screen or log that stores or shows setup links is added; if the queued record does not hold the link, this part is reported as unverified.
3. Retry the queue: no second notification.
4. Renewal: no notification, no notice change.

Anything not completed in the browser is reported as unverified, not passed.

## Also in this draft

The Entity 360 Web Users entry and left-list scrolling were planned, approved and checked separately earlier in this draft (five automated checks; opened with a real institution at two screen sizes; not yet tried as a non-admin officer). They ship when this draft is accepted and are listed in the change summary. That entry reuses the same tab, so it shows the new notice with no extra rule.

## Follow-up (separate item, not in this change)

Read-only staff list of institutions without a Primary User.

## Technical details

- One migration through the draft's migration tool: `entity_primary_user_status` (+ internal variant, grants), event configuration and templates. No table or queue-constraint change. It reaches your app only when this draft is accepted; the draft's own data never moves.
