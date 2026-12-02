# Work that needs no signed-in browser, done while QA sign-in is restored

Approving this returns me to execution for the items below. When QA sign-in works, I go straight back to the case programme with no further planning step.

## Confirmed today

- Totals: 77 PASS / 33 Partial / 8 Blocked / 227 Not tested / 24 Frozen; 268 open.
- The S16 correction is drafted for 26 routines and 8 read rules; 6 routines are behaviour-tested. The Primary User replacement fix is drafted but untested and still uses the old administrator check. Neither is applied.
- A "Conduct Analyst" role exists. No active QA account holds it.

## Conduct Analyst account (recommendation only, nothing assigned)

**QA-E4 Analyst** (`qa-e4-analyst@qa.olras.invalid`) is the best fit: a staff account with a single analyst role, already planned for both QA regulators, and not needed as maker or checker in the licensing journeys. It still needs your password reset. Renee Baptiste is kept without a regulator for the "sees nothing" negative test, and the Officer, Supervisor and Approver are needed for maker-checker separation.

## Work in this pass

1. **S16 tests.** Finish behaviour tests for the remaining 20 routines, all 8 read rules and the licence-certificate storage rule, including officer and Super Administrator paths. Each test builds synthetic accounts and links inside a transaction that is cancelled at the end, so nothing is kept. Results recorded routine by routine.
2. **Primary User replacement (DEF-E4-21).** Add the dedicated "assign Primary User" permission (held by no role until you grant it) and rewrite the replacement so the outgoing Primary User loses the institution's access unless independently authorized access remains, with no automatic Secondary or Authorised Representative conversion. All-regulators scope and the existing safeguards stay. Tested the same cancelled-transaction way.
3. **S6 amendment.** The access-request decision gives the same outcome for the outgoing Primary User, keeping reviewer-differs-from-decider, permission and scope checks.
4. **One coordinated change set.** S16, the replacement and the S6 amendment with exact undo and the safety conditions stated. Applied only when those conditions pass; otherwise it goes to you as one consolidated request.
5. **S7.** Finish the reader classification and the final rule text with its undo and impact list. Not applied; it waits for your separate approval.
6. **Functional defects with a known cause, inside the approved boundary** (screen-side only; anything needing a database change joins the consolidated request):
   - DEF-E3-81 supervisory plan creation from the institution's plan tab, with refusals shown.
   - DEF-E3-46b wording for received correspondence in the delivery panel.
   - DEF-E3-49 national ID reported missing in the declaration request.
   - Other display defects in the same group where the cause is already recorded.
   Each gets a regression test; each stays open until retested in the app after sign-in.
7. **Execution queue.** One ordered list of all 268 open cases: account to use, prerequisite, starting screen, data to create, held criterion, and what must be read back. Partial cases first, then Not tested, then Blocked.
8. **Regression.** Full automated suite and build after the changes.

## Not in this pass

- No case is marked PASS; nothing here counts as functional verification.
- No new security review beyond the items above.
- No role assignment, no account changes, no emails, payments, publishing, scheduler activation, scanner bypass or AML/CFT work.

## Report at the end of the pass

S16 results per routine and rule · state of the replacement, permission and S6 amendment · S7 package · defects fixed with tests · the execution queue · regression result · what still waits on you.

## Technical details

- Tests run as cancelled transactions against the shared database; fixtures use `@qa.olras.invalid` identities and never touch genuine rows.
- Change set and undo live under `.lovable/reviews/e4-b2/sql/v5/`; S7 under `.lovable/reviews/e4-b2/s7-final.md`.
- Queue is written to `.lovable/reviews/e4-b2/execution-queue.md` and as a sheet in the workbook.
