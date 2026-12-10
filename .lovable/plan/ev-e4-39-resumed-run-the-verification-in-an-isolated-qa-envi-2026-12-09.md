# EV-E4-39 resumed: run the verification in an isolated QA environment

## Where things stand (checked now, read-only)

- Shared preview: unchanged since the last attempt. No QA staff account has a regulator placement, the reviewer, approver and Finance accounts have never signed in, and the QA administrator still cannot manage any other QA account.
- Named QA sign-in was refused twice by the platform. It gets one attempt per new run and no retries.
- Isolated environment: this project supports a draft with its own test database (same code, same database structure, no live data, changes never reach the live app). One such draft already exists ("Manjeet") and belongs to someone else, so it will not be used.
- Totals: 85 PASS / 33 Partial / 7 Blocked / 220 Not tested / 24 Frozen (369). Journeys 0/26. Checkpoint: EV-E4-39.

## Step 1 - Access (one attempt, then move on)

1. Try named QA sign-in once as the applicant persona on the shared preview.
2. If it works, run on the shared preview with the personas already chosen.
3. If it is refused, do not retry. Go straight to Step 2.

## Step 2 - Build the isolated QA environment

1. Create a new draft named "QA Certification EV-E4-39" with its own test database. If the platform gives it the live database instead, stop and delete the draft without writing anything.
2. Confirm it matches the main project: same code commit, same newest database change in both migration sets, same function code. Record the comparison.
3. Seed synthetic records only, inside the draft database:
   - one QA regulator, sector, sub-sector and category
   - one licence type with its application form set, required documents, fee (XCD) and approval workflow
   - five separate accounts: applicant, second applicant (for isolation), reviewer, approver, Finance verifier, plus one Super Administrator used only for setup
   - each staff account gets only the role and regulator scope its step needs
4. Do the setup through the normal admin screens wherever a screen exists. Only the first Super Administrator and the accounts' starting passwords are created directly in the draft database, because an empty database has no one to sign in as. Every direct insert is recorded with its exact statements.
5. Outbound email stays suppressed (all accounts are registered QA identities), no payment gateway is configured, no scheduler is switched on.

## Step 3 - Licensing journey, in the requested order

Each case is run in a browser as the right persona, with a reload after every saved result.

1. Draft isolation: second applicant cannot see or open the first applicant's draft
2. Form validation, including the three-year projections rule
3. Review declaration accepted once and remembered after reload
4. Offline payment: details, proof, declaration, no duplicate entry
5. Submission and edit lock afterwards
6. Reviewer raises an RFI, applicant answers, reviewer continues
7. Finance verifies the offline payment
8. Final approval by the separate approver
9. Licence issued and visible to the applicant

## Step 4 - The 260 open cases

- Batch A first (33 Partial + 7 Blocked), then the 220 Not tested in batches B to G.
- Cases that depend on existing live records (for example a specific institution's history) are listed as "needs shared environment" rather than forced.
- A defect is reproduced in the browser, then fixed in the main project only if it is a screen or logic fix; database or security changes are proposed with exact statements and rollback and wait for approval.

## Step 5 - How results are recorded

- Every result names the environment, test ID, persona, steps, and the persisted state after reload, under `.lovable/reviews/e4-b2/results/`.
- Approving this plan approves the isolated draft as a certification environment for cases whose acceptance criteria do not depend on live records. Those cases are marked PASS with the environment stated beside them.
- Cases whose criteria need the shared environment stay at their current status with the isolated result noted as supporting evidence.
- Tracker and workbook are updated only for cases actually run. The 369 baseline and all case IDs and criteria stay as they are.

## Step 6 - Close-out

- The draft is kept (not accepted into the main project) so evidence can be re-checked; its synthetic accounts never exist in the live app, so there is nothing to remove there.
- No QA access change is made on the shared preview unless Step 1 succeeds; any that is made is listed with its removal.
- Final report: cases run, new totals, defects, and one grouped list of owner actions.

## If both routes fail

Stop, record the checkpoint, and report once:
1. Workspace owner or admin: send the run message in this chat, or allow named QA sign-in for this chat.
2. OLRAS Super Administrator: in Employee Management, set Regulator to "QA-B1 Regulator" for qa-e4-officer, qa-e4-approver and qa-s12-employee-2.

## Not touched

PayPal stays parked. AML/CFT stays frozen. Production accounts, permissions, live records, the "Manjeet" draft, D2, SEC-01 and other holds are left alone. No real email, no live charge, no publish.

## Technical details

- The draft is driven from its own chat thread; this thread hands it the full seeding and run instructions and receives its report.
- Seeding order follows the database's own guards: Super Administrator first (role grants cannot be self-granted), then regulator and taxonomy, then roles and scope, then form set and workflow.
- QA identities are registered in `qa_identity_registry` before any notification is queued so `qa_origin` is stamped.
- Version comparison uses the newest file in `supabase/migrations` and `drizzle/migrations` and the git commit of both surfaces.
