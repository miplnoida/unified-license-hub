# Functional completion - execution order from 2 December

Baseline (unchanged, no case run this turn): 77 PASS / 33 Partial / 8 Blocked / 227 Not tested / 24 Frozen = 369. Target 345 PASS on the 268 open cases in `.lovable/reviews/e4-b2/execution-queue.md`. No new inventory, no new security review. Effort: about 90% functional, at most 10% existing security items.

This conversation is in plan mode, where no case can be run and no file changed. Approving this starts execution at step 1 without a further plan.

## The one blocker: a QA session

Recorded today: signing in as a named QA account is refused for the current requester, and the automatic route signs in as the requester's own genuine account, which is not used. It has not been retried, because nothing has changed.

Owner actions - either one unblocks execution:

1. Fastest, no administrator needed: in the preview, sign out, sign in as `qa-e4-admin@qa.olras.invalid` (already works, no reset needed), then send the next message while still signed in. The session then follows the account signed in to the preview. Repeat with another QA account when a batch needs another role.
2. Or: a workspace admin or owner sends the next message and approves the sign-in card for each named QA account.

To make the other four QA accounts usable (Super Administrator, `/admin/users` -> row menu -> Reset password): `qa-e4-officer`, `qa-e4-supervisor`, `qa-e4-analyst`, `qa-e4-approver` (all `@qa.olras.invalid`). Then `/admin/operating-structure` -> People & Responsibilities -> Add responsibility -> A sector, as listed in `.lovable/reviews/e4-b2/scope-transition-checklist.md` section C. For Batch F add the Conduct Analyst role to QA-E4 Analyst and the Conduct Supervisor role to QA-E4 Supervisor, each with a responsibility under the isolated QA-B1 Regulator only. No QA account is given access to genuine FSRA institution records; conduct cases run on QA-B1 synthetic institutions and complaints. QA-B2 is not a precondition; cases that need it are recorded as blocked and skipped.

Passwords are never sent in chat.

## Execution on approval

1. Signed-out cases first (no session needed), skipping criteria already verified: the public-visitor criteria of the 17 open module 07 cases (service catalogue, public register, public complaint intake and tracking, boundary refusals). A case is PASS only when every one of its criteria is exercised in the browser; otherwise it stays Partial with the missing criterion named.
2. One sign-in check per turn using route 1 or 2. If a QA session is present, run every case that account can reach, in queue order: Batch A (33 Partial), then B, C, D, E, F, G. Each case: open the route, perform the action, check the result, reload and read back, record evidence, update status, move on. A blocked case is recorded with its exact reason and skipped. Where prerequisites allow, all three cases of a feature (positive, negative, persistence) are completed together so whole features and journeys become demonstrable. The workbook is updated after every 10-15 executed cases, and execution continues without waiting for instructions.
3. If no QA session is present: report it once and work the open functional defects that hold queue cases, inside the screen-only boundary, with tests: DEF-E3-49, -81, -55, -68, -69, -17, -27, -84, -56. Each stays "fixed, not browser-retested" until a QA session retests it.
4. Journeys for the management demonstration, reusing existing synthetic records, mapped to the existing 26 journeys: configuration and workflow setup; registration to licence issuance; post-licensing request; return submission to review; risk assessment to plan; examination to finding and corrective action; complaint to enforcement; correspondence, reports and audit. Each completed journey is reported with its routes, synthetic record references, screenshots and a short demonstration sequence.
5. Anything needing a database or backend change goes into one consolidated approval request (exact change, impact, verification, rollback); execution continues on independent cases meanwhile.
6. End of each working day: the management report in the requested format, with automated regression reported separately. Targets 130 / 190 / 245 / 300 / 345 are reported against actual results; variance is explained, never closed by marking incomplete cases PASS.

## Unchanged holds

Primary User replacement hold stays active. S7 and the membership one-Primary rule (DEF-E4-26, item A) stay unapplied until separately approved, receive no further effort unless they directly block a functional case or need immediate containment, and do not delay unrelated cases. 24 frozen cases untouched. No genuine records or accounts, no new QA accounts, no real payments or emails, no scanner bypass, no publishing, no scheduler runs.

## Technical details

- Session route 1 uses the preview-user identity of the requester's message; route 2 uses named-account sign-in with an approval card. Both last about 10 minutes and are renewed each turn.
- Records updated per round: workbook, `.lovable/reviews/functional-tracker.md`, defect register, `execution-queue.md` statuses, evidence under `.lovable/reviews/e4-b2/results/`.
- Checks per round with code changes: build entry, covering tests, full regression at the end of the day.
