# EV-E4-39 - QA access setup attempt under the standing approval (9 Dec 2026)

## Authority
Standing approval received 06:12 UTC: manage synthetic QA accounts, QA credentials and minimum QA-B1 roles/scope; personas kept separate.

## Account state read (read-only)
- Applicants: qa-s12-probe-1..4 active, no staff role.
- Staff never signed in: qa-e4-officer (Licensing Officer), qa-e4-analyst (Licensing Analyst), qa-e4-supervisor (Licensing Supervisor), qa-e4-approver (Approver/Decision-Maker), qa-s12-employee-2 (QA-E4 Application Review Clerk).
- qa-e4-admin (Security Administrator), last signed in 3 Dec.
- No role with a Finance name; no QA Finance verifier.
- All listed accounts are in the QA identity registry and on the undeliverable QA domain.

## Session attempt
- Requested: named session as qa-e4-admin (retried once; prerequisite changed by the standing approval).
- Result: REFUSED by the platform - only workspace admins and owners can open a session as a named account. Not retried again; no other named account tried.
- Platform alternative offered: a short-lived generic test user. NOT used: it is removed when the turn ends (records would be orphaned mid-journey), it is not in the QA identity registry (its notifications would not be suppressed as QA), and giving it staff authority would need direct role writes outside the admin screens.
- The requester's own account was not used.

## QA access changes made
None. No role, regulator placement, credential, account or record changed. Nothing to remove.

## Cases executed
None (every open case needs a signed-in QA persona; unchanged from EV-E4-38).

## Totals
85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369). Journeys 0/26.

## Owner action (platform-enforced)
A workspace admin or owner sends the run request in this chat (the named QA sign-in is then allowed), or signs in to the preview as qa-e4-admin@qa.olras.invalid and says so.
