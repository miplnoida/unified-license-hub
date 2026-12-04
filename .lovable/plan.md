# P0: New Application overwrites an existing draft

## What I confirmed (read-only, today)

Three faults combine. Each was read from the live routines, the screen code and the audit trail.

1. **The server hands back an old draft instead of creating a new one.** `create_application_draft` looks up the applicant's registration and returns any open application linked to it (draft, in progress, or awaiting correction), without comparing sector, sub-sector or category. The screen then treats that returned record as "the new application" and applies the newly chosen sector to it.
2. **A form save rewrites the whole answer set and the classification.** Each form save in `NewApplication.tsx` sends sector, sub-sector, category and a complete `forms_data` built from what the screen has in memory. Answers for any form the screen is not currently showing are dropped, not archived.
3. **The form-set update fails silently.** `syncServerFormApplicability` swallows errors, so an application can end with a new sector but the old form list.

Evidence, APP-2026-002015 (applicant rodneybay.registration@yopmail.com, created 23 Oct as Credit Unions):

```text
10:59:57  reopened by "New Application" (Credit Unions, draft)
11:00:08  form d75f6f3b saved under a second sector, status -> in progress
11:00:33  classification rewritten again
11:00:45  form 921888f5 saved under Commercial Bank; the d75f6f3b answers disappear
now       sector = Commercial Bank, licence type text still "Credit Unions ...",
          form list still the Credit Unions form (unchanged since 24 Oct)
```

Not yet confirmed: whether the screen also keeps the previous application's ID in memory when "New Application" is clicked while the wizard is already open. Step 1 checks this before any change.

## Historical check (read-only)

| Application | Finding |
|---|---|
| APP-2026-002015 | Overwritten today; one form's answers lost from the record, still held in the audit trail (11:00:33 entry). Unsubmitted, no payment. |
| APP-2026-002022 | Three classification changes, no answers lost (already restored earlier with your approval). |
| APP-2026-001929 | Two classification changes on 1 Sep, no answers lost; withdrawn. |

All other pre-licence applications show no classification change and no dropped answers in the audit trail. The check relies on audit entries, so a loss that was never audited would not appear.

## Fix

### Step 1 - Confirm the two open points
- Whether the wizard keeps a stale application ID when the URL no longer names a draft.
- Why the form-set update did not run for APP-2026-002015 (read its result without saving).

### Step 2 - Server (one migration, no existing rows changed)
- `create_application_draft`: pre-licence requests always insert a new application with its own ID and reference number. The "resume the open one" branch is removed. The registration link is still recorded.
- Double-click and refresh protection: the screen sends a one-time request token; a repeat call with the same token returns the application that token already created, under a per-applicant lock. Different tokens never merge.
- Same-classification duplicates stay governed by the existing rule (`apply_application_guard` and its trigger); nothing loosened.
- `application_draft_save`: refuses a change of sector, sub-sector or category (those change only through `application_classification_update`), and merges answers per form instead of replacing the set, so a save can never remove another form's answers.
- Edit locking unchanged: every path still calls `application_applicant_can_edit`; maker-checker untouched. Post-licence branch untouched.

### Step 3 - Screen (`NewApplication.tsx` only)
- "New Application" always starts with no application bound; the wizard resets whenever the URL names no draft, and is keyed to the draft ID so two tabs stay separate.
- Each save carries the application ID captured when it started; a reply for a different application is discarded.
- A form save sends only that form's answers; classification is no longer sent with it.
- A failed form-set update stops the step and shows the reason instead of continuing.
- Continue/Edit opens only the application named in the URL (already the case; kept).

### Step 4 - Verification
- Replace the mirror test `registrationHandoffReapply.test.ts` with the new rule; add tests for token repeat, per-form merge and classification refusal on save.
- Database proof inside rolled-back transactions as a QA applicant: A in sector 1, B in sector 2 give two IDs and two reference numbers; saving B leaves A's classification, answers and form list byte-identical; repeat token returns the same ID; submitted A refuses edits while B stays editable.
- Checksums of all existing applications before and after, to prove none changed.
- Targeted tests, build and lint baseline only; one browser pass of the seven scenarios goes on the QA checklist. Nothing is marked PASS without that pass.

## Recovery proposal (separate approval, not part of this change)
APP-2026-002015 only: restore its classification, licence type text and form list to one consistent sector of the applicant's choosing, and put the lost d75f6f3b answers back as archived answers from the audit entry. Exact statement and rollback will be shared for approval; nothing is touched until then.

## Technical details
- Files: `src/pages/NewApplication.tsx`, `src/lib/applicationGovernedOps.ts`, `src/test/registrationHandoffReapply.test.ts`, one new migration, a rule line in `drizzle/AGENTS.md`.
- Routines changed: `create_application_draft`, `application_draft_save`. Routines read but unchanged: `application_classification_update`, `apply_application_guard`, `application_applicant_can_edit`, `submit_application`.
- Rollback: restore the two previous routine bodies; no grants change in either direction.
