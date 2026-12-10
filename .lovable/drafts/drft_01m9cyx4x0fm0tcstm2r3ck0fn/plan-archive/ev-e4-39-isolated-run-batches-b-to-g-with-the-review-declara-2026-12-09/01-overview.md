# EV-E4-39 isolated run: Batches B to G, with the review declaration fixed first

## Where things stand (checked now)

- This draft still uses its own test database: 2 applications, no real users. Last saved point is Batch A.
- Totals: 88 PASS / 32 Partial / 7 Blocked / 218 Not tested / 24 Frozen (369). Journeys 0/26. 257 cases open.
- Batches run back to back with no approval stop between them. Each batch ends with workbook, tracker, inventory, evidence note and a saved commit, plus the next runnable case.

## Out of scope throughout

Publishing, live payments, PayPal, real email (suppression stays on), scheduler activation, AML/CFT (24 frozen cases), real people's data. Only synthetic QA records in this draft.

## Step 1 - Review declaration (first)

1. Before any code change, confirm the cause in the browser: record every draft save made when leaving Review, in order, and show which save overwrites the acceptance. The code shows two saves starting together when the step changes (one carrying the acceptance, one automatic without it), each reading the draft and writing it back whole.
2. Fix in this draft: the step change saves once and always carries the acceptance; the automatic save never writes over a newer acceptance. A recorded payment never stands in for a declaration that an answer change has cleared: after an answer changes, a fresh declaration is required even when payment is already recorded. Add a small test for each rule.
3. Verify in the browser with a new QA application: accept, leave and return 5 times, reload, open a fresh browser session - before offline payment and again after it. Then change one answer, before payment and again after payment is recorded, and confirm a fresh declaration is required each time and asked exactly once. Repeat the whole check on post-licence forms (a synthetic post-licence service is set up for it).
4. Record the exact code change so it can be carried to the main project (this draft is kept, not accepted).

## Step 2 - Batch B (admin, configuration, roles, workflow)

Priority order:

1. Save Roles on Employee Management (fails today with a database type error).
2. "Verify payments" cannot be given to any role from the screens.
3. Regulator configuration: no on-screen way to choose the working regulator; fee / fit-and-proper setting has no screen.
4. Then the remaining Batch B cases: sectors, licence types, form studio, policy governance, workflow configuration, fee and calendar configuration, staff roles and scope, sessions.

Items 1 and 2, the Finance read access to payments and the missing settings screen touch database or security rules. All fixes stay in this draft. For each I prepare the exact change and its rollback once, under `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/proposed-changes/`, and list them in the report for separate approval. Cases that depend on them stay at their current status with the isolated result as supporting evidence; all independent cases continue.

## Step 3 - Rechecks (statuses may go down)

- T04-04-C: criteria say "no manual DB intervention" and sign-in as the next authorised role. The earlier run needed a directly inserted fee / fit-and-proper setting and Admin level for the Finance account. Rerun with normal roles only; if it still needs either workaround, the status returns to Not tested with the evidence kept as supporting.
- T08-02-B: criteria are about the payment receipt. The earlier evidence covered payment verification refusals. Rerun the receipt-specific refusals (who can open or download the receipt and invoice, wrong state, invalid input, audit); if they are not all met, the status returns to Partial.
- J04: stays Partial until every required scenario and module link is verified; run and record every remaining criterion - rejection, withdrawal, correction and resubmission, licence application AI (advisory screen only), and the module links (03, 05, 06, 08, 09, 17) comparing source, portal, task and report.

## Step 4 - Batches C to G

- C: registration, licensing, fit and proper, fees, portal users.
- D: returns, prudential, planning, examinations, findings.
- E: complaints, enforcement.
- F: correspondence, documents, reports.
- G: Blocked cases and the 26 journeys.

Missing fixtures are recreated with synthetic data through the normal screens where the case allows it. A case whose criteria need existing shared records is recorded as "needs shared environment" and skipped to the next runnable case.

## Recording rules (unchanged)

- Positive journeys only through the browser as the right persona; direct calls only for read-only checks and refusal tests; reload after every saved result.
- PASS only when every acceptance criterion is met in the browser here and none depends on live records; environment written beside the status. Automated tests are never a PASS.
- 369-case baseline, IDs, steps and expected results unchanged. No weakening of tests or checks, no historical lint work. No passwords or keys in any file.

## Technical details

- Declaration fix: `src/pages/NewApplication.tsx` (`persistWizardStep`, `goToStep`, the step-change effect, `handleProceedToPayment`), `src/lib/applicationPaymentStep.ts` and its test, `src/pages/PostLicenseApplicationForms.tsx`.
- Proposed (not applied without approval): `sec_assign_user_roles` cast `ur.role::text = p.role::text`; `fee_management.verify_payment` row in the legacy `permissions` table; scoped Finance read rule on `payments` (DEF-E3-82); admin screen for `licensing_gate_configs`. Each with SQL and rollback.
- Evidence: `.lovable/reviews/e4-b2/results/ev-e4-39-isolated/batch-b.md` to `batch-g.md`, scripts and screenshots beside them; tracker `.lovable/reviews/functional-tracker.md`; workbook `OLRAS_Master_Certification-E3_v2.xlsx`; inventory via `tools/build_inventory.py`.

## Report at the end

Environment confirmation, cases run by test ID with result and evidence path, revised totals, defects with steps, proposed changes with rollback awaiting approval, cases needing the shared environment, and any owner action.
