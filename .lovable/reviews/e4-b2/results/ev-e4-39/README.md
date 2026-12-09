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

---

## Resumption 9 Dec 2026, 08:16 UTC - signed-in QA administrator tab

### Session
- Requester signed in to the preview as qa-e4-admin@qa.olras.invalid. Tab visible and usable: Supervisory Dashboard, account "QA-E4 Administrator". Only page text read; no token or cookie read.
- Named session as qa-s12-probe-1 requested once more: REFUSED (workspace admins and owners only). Not retried.

### What the QA administrator can do on screen (observed in the tab)
- Employee Management: 1 record - its own. No other QA account listed.
- Licensee Web Users: 0 records.
- Nothing was clicked beyond opening the two pages and typing in/clearing the list search. No reset, role or placement was attempted.

### Why (read-only database checks)
- qa-e4-admin has no regulator placement and no legacy app role; management reach requires the actor to hold a regulator that covers the target (`sec_can_manage_user` -> `sec_actor_covers_regulators`). No regulator = no reach (owner decision of 2 Dec, strict scope).
- qa-e4-officer, qa-e4-approver, qa-s12-employee-2 and the qa-s12-probe applicants also have no regulator placement, so no scoped administrator can cover them; only a Super Administrator can.
- qa-e4-approver holds a protected role: Super Administrator only, by rule.
- The administrator cannot place itself (privileged profile fields and self-grant guards). These controls were left as they are.

### QA access changes made
None. No password reset, role, regulator placement, account or record changed. Nothing to remove.

### Cases executed
None. Totals unchanged: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369). Journeys 0/26.

### Actions required (stated once)
1. Platform: a workspace admin or owner sends the next run message in this chat, so each QA account can be opened directly without password resets.
2. OLRAS: a Super Administrator, in Employee Management -> Edit profile, sets Regulator = "QA-B1 Regulator" for qa-e4-officer, qa-e4-approver and qa-s12-employee-2 (and qa-e4-admin if it is to do further QA setup).

---

## Resumption 9 Dec 2026, 08:27 UTC - isolated QA environment started

- Shared preview re-checked read-only: no QA staff account has a regulator placement; reviewer, approver and Finance accounts never signed in. Unchanged.
- Named QA sign-in as qa-s12-probe-1 attempted once for this run: REFUSED (workspace admins and owners only). Not retried.
- Owner approved the plan `.lovable/plan/ev-e4-39-resumed-run-the-verification-in-an-isolated-qa-envi-2026-12-09.md`, which approves an isolated draft as a certification environment for cases not dependent on live records.
- Draft "QA Certification EV-E4-39" created (drft_01m9cyx4x0fm0tcstm2r3ck0fn) from main commit ba70270aa, with its own test database. It was handed the full run: safety gate (stop if database is live), synthetic setup, licensing journey in the requested order, then the 260 open cases in batches. Evidence will be under `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/` in that draft.
- Shared preview: no QA access change, no record change. Nothing to remove.
- Cases executed so far in this thread: none. Totals unchanged until the draft reports browser evidence: 85 / 33 / 7 / 220 / 24 (369), journeys 0/26.
