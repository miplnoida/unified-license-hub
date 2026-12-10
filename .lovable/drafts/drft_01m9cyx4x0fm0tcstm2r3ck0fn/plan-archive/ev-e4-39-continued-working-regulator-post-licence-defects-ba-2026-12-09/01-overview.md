# EV-E4-39 continued: working regulator, post-licence defects, Batches B to G

Everything below happens only in the isolated QA draft "QA Certification EV-E4-39" (its own test database, synthetic QA records, email suppressed). PayPal, live payments, publishing and AML/CFT stay out of scope. The four prepared database and security changes (P1 to P4) stay pending and are not applied.

## Step 1 - Working regulator on configuration screens

What was confirmed today
- The remembered regulator is used by Master Configuration, Fee Management, Form Builder, Workflows, Return Configuration, Return Configs, Due Dates, Late Fees, Cut-off, Licence Action Forms and Licence Expiry settings, for both lists and saves.
- A chooser exists in the code but is shown on no page, and its options are every active regulator the account can read, not the regulators the account may manage.
- The server already has rules that answer "which regulators may this account act for".

What changes
- A "Working regulator" chooser appears at the top of each configuration screen listed above (one shared control, same position on every screen).
- Its options are only the regulators the signed-in admin is authorised to manage, taken from the server. One option: shown as a fixed label. None: the screen says so and offers no save.
- A remembered choice that is no longer authorised is dropped and replaced by an authorised one.
- Lists and saves on those screens use the selected regulator consistently; screens that today mix "selected regulator" and "everything" are aligned.
- Server-side scope checks are left exactly as they are. The chooser never grants anything.
- Rule tests for the option list and the stale-choice handling.

Verification in the browser
- Super Administrator: switch regulator, lists change on each screen, a new sector / fee / workflow is saved under the selected regulator and persists after reload.
- A scoped QA admin: only its own regulator is offered; a direct save for another regulator is still refused by the server.
- Closes D-ISO-01 in the draft if all of the above holds.

Memory: the earlier owner preference "no on-screen chooser, lists never narrowed" is replaced by this decision.

## Step 2 - Post-licence defects (kept open until retested)

What was confirmed today
- The server accepts a service for post-licence requests only when its lifecycle stage is "post-licence" or "renewal". The Services screen has no field for it (D-ISO-13).
- The issued licence LIC-2026-000001 is held under the applicant's account id; the institution record is separate (D-ISO-15).

Work
1. Trace the Services screen save end to end. If the existing save command already accepts the stage, add a "Used for" field (New licence / Post-licence / Renewal) to the screen - a screen fix made in the draft. If the server refuses it, prepare the exact change with rollback as P5 and leave it pending.
2. Trace why "Proceed to Application" showed nothing (D-ISO-14) and show the server's reason next to the button, in plain words, with what the user can do. The request page also stops offering services the server will refuse where that can be read without a database change.
3. Write `licence-ownership-links.md` before proposing anything: how the approved applicant account, the institution record, the Primary User membership and the legal licence holder are linked at registration approval, at licence issue and at Primary User creation, with the rows from this draft as the worked example, and which check refuses the Primary User. Options and their effects listed; no change to any licence record. Any ownership change becomes a separate pending proposal (P6) with rollback.
4. Retest the post-licence declaration (remembered after reload and fresh sign-in, asked again after an answer change) as soon as a request can be created through the normal browser flow. If it still cannot, the exact dependency is recorded and the test stays open.

## Step 3 - J04 rejection and withdrawal

- Publish a new version of the QA approval workflow that allows Reject at the final decision (through the Workflows screen).
- A new synthetic applicant application for rejection; another for withdrawal by the applicant. Each through the normal browser flow, with state checked after reload for applicant and staff.
- J04 stays Partial until every workbook criterion and module link is evidenced; the remaining-criteria table is updated.

## Step 4 - Batch B, from T01-03-B

Remaining 39 cases in order: T01-03-B, T01-05-B, T19-03-A, then T01-02-A/B/C, T01-04-A/B/C, T01-05-A/C, T01-06-A/C (calendar and holiday refusals complete T01-06-B), T19-01-B/C, T19-03-C, T19-05-A/B/C and the eleven identity B/C cases.
Not forced: T19-06, T19-07, T19-08 (backup, load, cutover) - listed as needing the shared environment.

## Step 5 - Batches C to G

Run straight on, in inventory order, without waiting between batches. Missing fixtures are recreated with synthetic data through the screens where the case allows it.

## How every batch is handled

- Positive journeys in the browser as the right persona; direct reads only to confirm; direct calls only for refusal tests.
- A blocked case is skipped at once: the exact dependency and the affected test IDs go into a "Skipped" table, and the next independent case runs.
- PASS only when all workbook criteria are met in the browser here and do not depend on live records. Statuses are lowered when evidence falls short.
- Defects: reproduced with steps. Screen defects confirmed in the draft are fixed in the draft with a rule test; database or security defects get one prepared change with rollback, left pending.
- After each batch: evidence note under `ev-e4-39-isolated/`, tracker, workbook and inventory updated by test ID, revised totals against 88 PASS / 34 Partial / 7 Blocked / 216 Not tested / 24 Frozen (369), journeys 0/26, next runnable case, commit.
- Only an exact decision or action that genuinely needs the owner is escalated, once.

## Technical details

- Chooser options: `user_regulator_scope_for` / `sec_user_regulators` (confirm which is callable by a signed-in account for `settings.edit`; no new function unless neither is, in which case it is prepared as a pending proposal and the chooser falls back to readable regulators with the limitation recorded). `RegulatorContext` keeps the stored id as a preference only; new `useManagedRegulators` hook and a `WorkingRegulatorBar` wrapping `RegulatorSwitcher`.
- Screens: `MasterConfiguration`, `FeeManagement`, `FormBuilder`, `WorkflowList`, `ReturnConfiguration`, `returns/*Page`, `LicenseActionFormsPage`, `LicenseExpirySettings`. Remove WorkflowList's silent auto-switch to the regulator with most workflows.
- Post-licence: `services.lifecycle_stage` checked by `post_license_service_applicability` against `post_license_service_stages()` = post_license, renewal; `licenses.holder_id` vs `licensees.id` / `entity_user_memberships`; `entity_license_entitlements`; `NewPostLicenseApplication.handleProceed` and `applicationCreateDraft`.
- AGENTS.md: replace the "active regulator is only a UI preference" wording for configuration screens with one rule for the visible chooser.
