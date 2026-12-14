# Primary User after licence issue: close the open checks

Scope: this draft only. No real emails, no real payments, no scheduler activation, nothing published. The AML/CFT freeze is respected: the journey uses a non-AML sector.

## What I confirmed before writing this

- This draft has no applications, licences, registered applicants or notification log rows yet. It does already hold configuration (sectors, forms, approval workflows, regulators).
- The server rule for "a Primary User exists" (`create-web-user/primaryUserRule.ts`) counts any link marked active, ignoring its dates, and any approved membership not past its end date. The notice uses the stricter dated test. That is the mismatch.
- Licensee Web Users (`ManageWebUsers.tsx`) decides from account labels (`role` / `user_type`).
- Reset Password on Web Users generates the temporary password itself and never shows it. For a registered QA identity the server keeps that password and sends no email; for anyone else it discards it.
- The retry queue has no screen. It is only run by the background worker.

## Order of work

### 1. Primary User rule (item 2)

1. First, in the browser as the administrator: on DEMO AML 06 Rodney Bay Payments Ltd (test Primary User ended), press Create Primary User with a new `@qa.olras.invalid` address and record exactly what happens. No code is changed before this.
2. Then make `create-web-user` read `entity_primary_user_status_internal` — the same routine behind the notice and the button — and have `primaryUserRule.ts` decide from that answer. The old row-by-row counting is removed. A failed read refuses the creation (no account created).
3. Tests:
   - rule test: status "has a Primary User" refuses a second one; "none" allows; unreadable status refuses;
   - server check (rolled back): an active link whose end date has passed counts as no Primary User; an ended user (revoked membership, deactivated link) counts as none; a current one counts;
   - browser: after the fix, the ended-user institution accepts a new Primary User and refuses a second.
4. No structural database change is needed for this.

### 2. Licensee Web Users (item 3)

- When "Primary User" is chosen for an institution, the screen reads `entity_primary_user_status`. Has one: the choice is refused with the existing message. Read failed or still loading: Primary cannot be chosen. The server stays the authority.
- The row labels and the count card keep describing accounts; only the "may I create a Primary User" decision changes.
- Remove the matching entry from the known-issues note and update the rule line in `src/lib/AGENTS.md`.

### 3. Licence issue journey in the browser (item 1)

Everything through the screens, with realistic names:

1. Administrator: add a sector (with sub-sector and category), a form with a published version, a fee, and an approval workflow for it, under one regulator.
2. Register a pre-licensee applicant with a `@qa.olras.invalid` address; staff approve the registration.
3. Applicant: start the application, complete the form, pay with the built-in payment simulation, submit.
4. `draft-officer-one` processes; `draft-officer-two` gives final approval (approver differs from filer and from the first officer).
5. Checks after issue:
   - applicant account unchanged (same type, role, no institution link) — read-only comparison before/after;
   - one queued notification for the licence — read-only;
   - approval dialog shows "Primary User not yet created" with the Web Users link;
   - notice on Licence detail, link opens the Web Users tab;
   - Generate licence message on Approved Licensees;
   - applicant signs in and sees the approved note on their licence page;
   - renewal of the same licence through the screens raises no notification.
6. Queue retry: there is no screen for it. I will run the worker once directly in this draft (not the scheduler) and confirm nothing new is queued or created. It will be reported as "run directly, not through a screen". If you would rather leave it unverified, say so when reviewing this plan.

Two verification-only reads, nothing stored or shown anywhere new:
- the registration verification code is read from this draft's own record, because a QA address receives no email;
- as in the earlier approval, any setup link is read from the queued email record only.

### 4. QA Primary User sign-in (item 4)

1. Create the Primary User for the newly licensed institution from Web Users.
2. Confirm the account is a registered QA identity (read-only). If it is not, I stop and report — I will not register it by hand.
3. Press Reset Password. The temporary password is the one the screen itself sends; the test browser reads it from its own outgoing request. No field, screen or log is added.
4. Sign in, complete the forced password change, and confirm the post-licence menus (returns, post-licence services, My Institution) are present and the applicant-only ones are not.

### 5. "Administrators told instead" record (item 5)

- It is written to the notification log (`notification_dispatch_log`) with reason `permission_holders_empty_fallback_regulator_admins`, next to the existing no-recipient record, carrying the event and the licence's institution.
- To show a real one, the journey's regulator will have an `admin`-role account but no holder of `user_management.create`, so the issue in step 3 produces it. The entry (id, time, event, reason, recipients) goes into the evidence note with the query used.
- Consequence: in the browser journey the notification reaches the fallback administrators. The normal permission-holder path stays proven by the rolled-back server check only, and I will say so.

### 6. Full suite and type check (item 6)

- Run the whole test suite and the type check once, after all changes.
- Report totals and every failing file. Failures caused by this work are fixed. Failures that existed before (for example the 7 known ones in the form-builder sign-in test file) are listed, not altered.

## Reporting

- Evidence added to `.lovable/reviews/licensing/primary-user-required-2026-12-14.md`: each check, how it was done (screen / read-only / run directly), result, screenshots.
- Rollback note updated: `create-web-user` joins the list of functions to redeploy.
- Anything not completed in the browser stays listed as unverified, with the reason.

## Technical details

- Files: `supabase/functions/create-web-user/index.ts`, `primaryUserRule.ts`, `src/test/security/singlePrimaryUser.test.ts`, `src/pages/admin/ManageWebUsers.tsx`, a new server check under `.lovable/reviews/licensing/`, `src/lib/AGENTS.md`, `supabase/functions/AGENTS.md`.
- Draft data created by the journey stays in this draft. Any extra staff account needed (the regulator `admin`) goes in the journey snapshot file, not the shared example data.
- Accepting the draft still brings only the structural change already recorded; none of this draft's data moves to your app.
