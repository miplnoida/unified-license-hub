# EV-E4-39 resume: green checks, P5/P6 approval, verification from T01-05-B through Batch G

## What I confirmed today (read-only)

- The isolated draft "QA Certification EV-E4-39" is no longer open: it was accepted into the main project. The only open draft is "Manjeet". A new isolated QA draft has to be created from the latest main; it gets its own empty test database.
- Saved checkpoint in the tracker: 88 PASS / 34 Partial / 7 Blocked / 216 Not tested / 24 Frozen (369), journeys 0/26, next runnable case T01-05-B.
- Checks run on latest main (commit 53611b4db):
  - Frontend tests: 9 failing of 2543 (3 files).
    - `batch1FormBuilderAuth.test.tsx` (7): the test's stand-in for the form hooks lacks `useFormVersions`, which the builder now uses.
    - `batch1FoundationGuards.test.tsx` (1): "new sectors require an explicit regulator" - save was called once when it should not be.
    - `rbac/actionCoverage.test.ts` (1): 7 unguarded action sites, including `ForgotPassword.tsx:152`.
  - Lint: fails - new `no-explicit-any` violations above the recorded baseline (recent test files, `RegistrationSuccess.tsx`, `register-pre-licensee`, and the PayPal server files).
  - Authorization checks: parity, alias, centralisation and nav icons pass; `verify-atomic-authz` fails on `WebUsersTab.tsx:270` (`manage-web-user` call).
- Clean database startup: not reproduced yet - the sandbox has no Docker, so `supabase start` cannot run here. The project holds 1,634 files in `supabase/migrations` (CI applies these with `supabase db reset --no-seed`) and 95 in `drizzle/migrations`. The cause is unconfirmed; finding it is step 1.
- P5 and P6 files exist with rollbacks and were never applied (review below).

## Step 1 - New isolated QA draft from latest main

Approved by you for the new isolated QA draft only. Create the draft (own test database, no live data). All work below happens there. Nothing is published; main is untouched until you accept the draft.

## Step 2 - P5 and P6 trial in the draft's own database (first)

See the review and approval request in Step 4; the trial itself runs before anything else so the request is ready early.

## Step 3 - Clean startup and full CI (starting from CI run 1820)

1. Read CI run 1820's log for the first failing statement and file. If the log cannot be read from the sandbox, reproduce it with plain PostgreSQL (throwaway local server, platform roles/schemas/extensions, every migration in order) - diagnosis only, not proof.
2. Fix the failure in the migration where the apply sequence stops, so a fresh install gets past that point. The change is the smallest that makes that statement apply on an empty database (ordering, existence guard, or dependency created earlier); the security restriction that migration sets stays exactly as strict, and the end state on an already-migrated database is unchanged. Repeat for any later stop until the sequence completes.
3. Frontend tests: complete the hook stand-in in the form-builder test; trace the sector test to the screen or the test and fix the real fault; guard the 7 unguarded action sites with the permission the server enforces.
4. Lint: replace each new `any` with a proper type; the baseline is not regenerated or enlarged. PayPal files get types only, PayPal stays parked.
5. Authorization checks: add the missing ripgrep dependency to the CI job that needs it (install step, no check altered); resolve `WebUsersTab.tsx:270` by confirming `manage-web-user` enforces the permission in the same server call and recording the documented allowlist entry, or moving the check server-side if it does not.
6. Proof: a full Supabase CI run on the draft's branch that is green for startup, migration apply and every check. Local runs are supporting evidence only. Evidence note `.lovable/reviews/ci/fresh-database-<date>.md` with the run number. No test, threshold or security check is removed, skipped or loosened.

## Step 4 - P5, P5b and P6: one approval request for the shared database

Review so far (from the prepared files):

- P5 (D-ISO-19): adds `config_regulator_scope_ok` and one refusal inside `config_save`. A record carrying a regulator is saved only by a Super Administrator, a holder of the table's permission with scope for that regulator, or (permission without explicit scope) for the caller's own regulator. Both the new and the stored regulator are checked, so a record cannot be moved between regulators. Records without a regulator behave as today.
  - Gap to raise in the request: retire and delete (`config_retire`, `config_delete`) do not yet have the same guard. If the trial shows the same bypass there, P5b goes into the same request with its own rollback; otherwise it is left out with the reason.
  - To verify before asking: the unscoped-permission fallback, and that the helper is not callable by signed-out visitors.
- P6 (D-ISO-15): adds `license_institution_id` and uses it in `resolve_post_license_intake_context` and `can_act_on_specific_license`. It reads the institution through the links recorded at issue; it contains no statement that changes a licence row.
  - To verify before asking: every other creation check that still reads the licence holder directly, and that a user of a different institution is still refused.

In the draft's test database I will apply both, run the retests, apply the rollbacks to prove they restore the previous routines, then re-apply. The single approval request will contain: exact SQL, exact rollback, what each changes in plain words, retest results from the draft, and the proposed retests after approval:

- P5: scoped administrator saving another regulator's fee/sector is refused on screen and by direct call; own-regulator save succeeds with read-back; Super Administrator unaffected; platform-wide records unaffected.
- P6: institution Primary User creates a post-licence request in the browser with persisted read-back; licence rows compared before and after (unchanged); other institution's user refused; staff views unchanged.

Approval is needed for applying them to the shared database; work in the draft continues meanwhile. P1-P4 stay as they are (not part of this request).

## Step 5 - Verification from T01-05-B through Batch G

- Rebuild synthetic QA fixtures through the screens in the new draft (the previous draft's test data does not carry over): regulator, taxonomy, forms, workflow, staff personas, applicant, institution Primary User. Positive journeys only through the browser; direct calls only for read-only checks and refusal tests.
- Starts as soon as the draft is usable and runs alongside CI and approvals. Blockers are recorded by test ID and skipped.
- Order: T01-05-B, T01-05-A/C, T19-03-A, rest of Batch B, then C, D, E, F, G without pausing between batches.
- PASS only with browser evidence, and for writes a persisted read-back. Otherwise Partial / Blocked / Not tested with the exact dependency.
- Defects inside the draft's scope are fixed, tested and retested; database or security changes are prepared with rollback and added to the approval request rather than applied to the shared database.
- After each batch: update `functional-tracker.md`, the workbook `OLRAS_Master_Certification-E3_v2.xlsx`, the open-case inventory, and an evidence note under `results/`. The 369 baseline and criteria stay fixed.

## Standing limits kept

Synthetic QA records only; outbound email suppressed; no publishing; no live payments; PayPal parked; AML/CFT frozen (24 frozen cases untouched); D2, SEC-01 and other holds unchanged; no changes to genuine accounts or Apex memberships; T19-06/07/08 stay recorded as needing a shared or production-like environment.

## Escalated to you only if needed

- Approval of P5 (+P5b) and P6 for the shared database.
- Any other action on the shared environment that needs approval.
- If the CI run cannot be started or read from the draft, I will say so and name what is needed.

## Technical details

- Fresh-database proof tooling: `/usr/bin/postgres` + `psql` in the sandbox, bootstrap script kept at `scripts/ci/fresh-db-apply.sh` so the proof is repeatable.
- Draft database changes go through the migration tool (lands in the draft's own database); exact copies and rollbacks saved under `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/proposed-changes/`.
- Lint baseline: `scripts/lint-baseline.mjs` must pass with `--no-expansion`.
