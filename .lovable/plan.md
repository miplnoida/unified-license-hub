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

Create the draft (own test database, no live data). All work below happens there. Nothing is published; main is untouched until you accept the draft.

## Step 2 - Clean startup and full CI

1. Reproduce the fresh-database failure: start a throwaway local PostgreSQL in the sandbox with the roles, schemas and extensions the platform normally provides, apply every migration in order, and capture the first failing statement. If the failure is in the startup itself (config, seed, extension), read the CI log for the exact error.
2. Fix the cause with the smallest change. Preference order: correct ordering/guard in a new migration; an idempotent guard in the failing file only if no later migration can repair it. No applied migration is rewritten in meaning.
3. Proof: full apply from empty to the latest migration with zero errors, then the database test folders the CI runs, logged to `.lovable/reviews/ci/fresh-database-<date>.md`.
4. Frontend tests: complete the hook stand-in in the form-builder test; trace the sector test to either the screen or the test and fix the real fault; guard the 7 action sites with the permission the server enforces (public pages such as Forgot Password get the existing public disposition, not a weakened floor).
5. Lint: remove each new `any` with a proper type. The baseline file is not regenerated or enlarged. PayPal files get types only - no behaviour change, PayPal stays parked.
6. Atomic authorization: confirm `manage-web-user` enforces the permission server-side in the same call; if so, record the documented allowlist entry the check provides for that case; if not, move the check into the server call.
7. Run the whole CI list (typecheck, lint, build, all frontend tests, every RBAC/rule-engine/write-contract script, database tests). No test, threshold or security check is removed, skipped or loosened.

## Step 3 - P5 and P6: one approval request

Review so far (from the prepared files):

- P5 (D-ISO-19): adds `config_regulator_scope_ok` and one refusal inside `config_save`. A record carrying a regulator is saved only by a Super Administrator, a holder of the table's permission with scope for that regulator, or (permission without explicit scope) for the caller's own regulator. Both the new and the stored regulator are checked, so a record cannot be moved between regulators. Records without a regulator behave as today.
  - Gap to raise in the request: retire and delete (`config_retire`, `config_delete`) do not yet have the same guard. I will propose it as P5b in the same request.
  - To verify before asking: the unscoped-permission fallback, and that the helper is not callable by signed-out visitors.
- P6 (D-ISO-15): adds `license_institution_id` and uses it in `resolve_post_license_intake_context` and `can_act_on_specific_license`. It reads the institution through the links recorded at issue; it contains no statement that changes a licence row.
  - To verify before asking: every other creation check that still reads the licence holder directly, and that a user of a different institution is still refused.

In the draft's test database I will apply both, run the retests, apply the rollbacks to prove they restore the previous routines, then re-apply. The single approval request will contain: exact SQL, exact rollback, what each changes in plain words, retest results from the draft, and the proposed retests after approval:

- P5: scoped administrator saving another regulator's fee/sector is refused on screen and by direct call; own-regulator save succeeds with read-back; Super Administrator unaffected; platform-wide records unaffected.
- P6: institution Primary User creates a post-licence request in the browser with persisted read-back; licence rows compared before and after (unchanged); other institution's user refused; staff views unchanged.

Approval is needed for applying them to the shared database; work in the draft continues meanwhile. P1-P4 stay as they are (not part of this request).

## Step 4 - Verification from T01-05-B through Batch G

- Rebuild synthetic QA fixtures through the screens in the new draft (the previous draft's test data does not carry over): regulator, taxonomy, forms, workflow, staff personas, applicant, institution Primary User. Positive journeys only through the browser; direct calls only for read-only checks and refusal tests.
- Order: T01-05-B, T01-05-A/C, T19-03-A, rest of Batch B, then C, D, E, F, G without pausing between batches.
- PASS only with browser evidence, and for writes a persisted read-back. Otherwise Partial / Blocked / Not tested with the exact dependency.
- Defects inside the draft's scope are fixed, tested and retested; database or security changes are prepared with rollback and added to the approval request rather than applied to the shared database.
- After each batch: update `functional-tracker.md`, the workbook `OLRAS_Master_Certification-E3_v2.xlsx`, the open-case inventory, and an evidence note under `results/`. The 369 baseline and criteria stay fixed.

## Standing limits kept

Synthetic QA records only; outbound email suppressed; no publishing; no live payments; PayPal parked; AML/CFT frozen (24 frozen cases untouched); D2, SEC-01 and other holds unchanged; no changes to genuine accounts or Apex memberships; T19-06/07/08 stay recorded as needing a shared or production-like environment.

## Escalated to you only if needed

- Approval of P5 (+P5b) and P6 for the shared database.
- Any case that needs the shared environment or a real mailbox.

## Technical details

- Fresh-database proof tooling: `/usr/bin/postgres` + `psql` in the sandbox, bootstrap script kept at `scripts/ci/fresh-db-apply.sh` so the proof is repeatable.
- Draft database changes go through the migration tool (lands in the draft's own database); exact copies and rollbacks saved under `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/proposed-changes/`.
- Lint baseline: `scripts/lint-baseline.mjs` must pass with `--no-expansion`.
