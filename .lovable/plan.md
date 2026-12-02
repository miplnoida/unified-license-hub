# S16 + DEF-E4-21 coordinated remediation, DEF-E4-23, S7 completion, regression, certification

Your decisions of 15:09 and conditions of 15:16 IST are adopted as written. The project is in plan mode, so approving this card is what lets me start; no further plan follows.

## New findings from the wider search just run (read-only)

Your step 2 search already shows the problem is wider than the seven routines and two rules in the S16 draft:

- **Institution links (first store).** No link today is ended, expired or future-dated (0 / 0 / 0), so nobody currently has residual access. Five more routines test "active" but ignore start and end dates (`is_primary_user_of`, `external_user_entity_ids`, access-request submit and authority, the link-change notifier).
- **Institution memberships (second store).** Three routines read memberships with no status test at all (`compliance_return_can_file`, `identity_integrity_report`, `entity_merge_preview`); about 20 read them without the end date. 29 membership rows exist, none active. Four read rules use memberships (post-licence effects and acknowledgements, establishments and their events); each must be read to confirm the status test.
- One file-storage rule (licence certificate, holder read) depends on the institution association.
- Backend functions touching either store: `send-correspondence`, `manage-web-user`, `create-web-user`, `dispatch-notification-event` (plus the frozen certification fixture, which stays untouched).

Not every hit is a defect (reports and previews may list ended links on purpose); each is classified before anything changes.

## Step 1 - Complete the authorization-path review

One table, `e4-b2/s16-review.md`: every routine, read rule, storage rule, backend function, export and screen that decides access from an institution link, membership, institution association or point-of-contact mapping; what it accepts (active / ended / expired / future-dated); verdict (grants access wrongly, correct, or reporting only). Screens are listed for consistency but are not treated as a boundary.

## Step 2 - Final S16 text

- One shared rule, "this person has a current link to this institution" (active, started, not ended), used by every access routine found in Step 1, so the tests cannot drift apart again. Same for memberships (approved status, within dates).
- Each changed routine keeps everything else byte-identical; rollback is the live text captured before the change, verified by hash.
- Officer and Super Administrator branches are not edited.

## Step 3 - Final DEF-E4-21 text

As drafted in `e4-b2/sql/v4`, with your corrections:

- Authority: the existing Primary User assignment permission, identified from the catalogue and the screen's gate first. If no dedicated permission exists today, I stop and show you the options rather than invent one.
- Strict all-regulators scope, institution restrictions and incoming-user eligibility unchanged from S13.
- The incoming user receives only the predefined Primary User portal role, resolved by its fixed name inside the command; no role identifier is accepted from the caller; staff, administrator and protected roles can never be produced by it.
- The general role-assignment guard is not edited. The command writes the predefined role under its own authorization through a narrow, command-local allowance limited to that one role and that one transaction; the exact mechanism and its text are shown in the review file before applying.
- Outgoing user reconciled across profile, older role rows, canonical and dynamic roles according to remaining access (Primary elsewhere kept; approved Secondary kept; otherwise ordinary applicant).
- Activity-log entry: actor, institution, outgoing user, incoming user, outcome.
- Institution-level lock plus fixed account lock order; the one-active-Primary index stays.

## Step 4 - Cancelled synthetic tests (nothing persists)

Synthetic accounts and institutions only, inside one transaction that is always cancelled:

- Link states: active, inactive, expired, future-dated, replaced - against every routine and rule changed.
- Outgoing user: loses everything; keeps Primary elsewhere; keeps approved Secondary.
- Incoming user: all assignments present; only the predefined role.
- Officers in scope, out of scope, and Super Administrator: unchanged results before and after.
- Refusals: already Primary, cross-institution, staff or protected target, caller-supplied role.
- Two simultaneous replacements in two sessions: one waits, never two active.
- History: ended links, role history and activity-log rows still present.
- Apply-then-rollback inside the cancelled transaction; hashes equal the live text.

Apply S16 and DEF-E4-21 together only if every check passes. If any unauthorized access remains or legitimate access is lost, I stop and report.

## Step 5 - DEF-E4-23

Own-profile "Primary user" label reads an active Primary User link for the signed-in person, not the account type. Rule in a small tested helper; cases: applicant, active Primary User, Secondary User, replaced Primary User.

## Step 6 - S7 completion (not applied)

Finish `e4-b2/s7-final.md`: confirmed classification of the 58 reads, 11 views and backend readers; record-bound name lookups and context-bound pickers; screen changes; authorization tests (cancelled); executable rollback. Then wait for your final yes.

## Step 7 - Regression

- New tests: DEF-E4-20 (account-creating functions stamp type and role after their gate), DEF-E4-21 (no invalid account type; predefined role only), DEF-E4-22 (shared current-link rule used by every access routine listed), DEF-E4-23 (label rule).
- Full suite, typecheck, build, the existing CI scripts; lint debt recorded, nothing weakened.

## Step 8 - Functional certification in parallel

- Cases that need no staff sign-in or regulator assignment: signed-out and public journeys, pre-licence registration, and existing Partial cases whose missing part is now covered by the applied packages.
- Signed-in staff cases stay Blocked until the QA administrator signs in through the preview or the checklist is done; they are not passed on source reading.
- Workbook, tracker, defect register and cleanup inventory updated after each batch. Original 369 IDs and criteria unchanged. Baseline 77 / 33 / 8 / 227 / 24.

## Step 9 - Report

Execution results for S16 and DEF-E4-21, positive and negative access verification, DEF-E4-23, regression figures, S7 readiness, case IDs executed, new totals, blockers.

## Conditions added at 15:16 IST

- S16 reviews both membership stores together with profile associations, point-of-contact mappings and effective role assignments; an ended, inactive, expired or future-dated membership must not regain access by any other path. Ended records stay readable for authorized reporting only. Read, create, update, submit, approve, download, export and direct API paths are each checked where they exist.
- DEF-E4-21: the command-local grant uses no session flag, metadata or reusable bypass a caller could set. The predefined role is resolved inside the command; a missing, duplicate or unexpected mapping refuses the whole operation. If no suitable Primary User assignment permission exists, only this package stops and I present the exact options.
- Tests exercise real authorization behaviour. The two-session test uses isolated synthetic fixtures, separate transactions and verified cleanup.
- Independent functional cases start immediately, alongside the security work.

## Safeguards (unchanged)

No real emails or payments, no publishing, scheduler activation or scanner bypass, no AML/CFT work, no change to genuine accounts or unrelated records, no replacement QA accounts. Database changes limited to S16 + DEF-E4-21 once their checks pass; S7 only after your final yes.

## Still needed from you

- Checklist sections A-D (password resets, QA-B2, regulator assignments, two-regulator institution).
- QA administrator signed in through the preview when you want the browser checks run.
