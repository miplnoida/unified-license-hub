# Continue Modules 10-11 from the saved checkpoint

The attached file is a copy of the last status report and carries no new instruction, so this plan continues from that report: 35 of 45 PASS (Prudential 20/21, AML/CFT 15/24). Ten cases remain Partial: nine in AML/CFT and T10-01-A. Your approval of 14:02 UTC is folded in below.

## Time budget (about 102 minutes left of 142)

| Block | Minutes |
|---|---|
| AML/CFT: close the 9 Partial cases | 70 |
| Prudential T10-01-A | 12 |
| Regression, tracker, workbook, final report | 20 |

## Order of work

1. **T11-08-A and T11-06-A** - take finding SF-AML-2026-00001 through its lifecycle to completion on screen, record an outcome evaluation, and resolve why the portfolio shows 0 open findings while the overview shows 1.
2. **T11-07-B** - refuse a review date in the past when a schedule decision is recorded, with a clear message on screen, then retest.
3. **T11-07-A** - verify the changed-risk notice after the Moderate to Severe publication, using the held email queue and in-app notices only.
4. **T11-06-A** - author a deadline and response policy on the policy components screen, bind it in a new package version, have a second officer approve and activate it, then show deadlines and escalation on a consequence.
5. **T11-01-A, T11-02-A, T11-03-A, T11-03-C** - author a new methodology version on screen with dimensions, weights, questions, a materiality rule and structured facts; publish it through independent approval; run a short assessment that shows relevant questions only and facts traced to their sources.
6. **T11-08-C** - reconcile the exported management report line by line against the assessments.
7. **T10-01-A** - create a small return form collecting Total Equity and Total Assets through Form Management, file and accept a return, and confirm the new formula is applied. If it cannot be shown in 12 minutes it stays Partial.
8. **AML/CFT portfolio access** - align the page and the server as described below, then retest.
9. **Closure** - automated regression tests for every changed rule and structure change, the latest app check and type check, the targeted Fit & Proper regression check, the two orphan enforcement cases, then the tracker, the workbook and the consolidated 45-case report.
10. **Structure-change numbering against the app** - the app had already reached number 0166 at the last review, and this draft uses 0157 to 0167. List the overlaps and write the renumbering steps. Nothing is merged, accepted or published.

## Rules kept

- A case is PASS only with browser evidence from the invented staff accounts; anything short of that stays Partial with the reason stated.
- A defect stuck for more than 10 minutes is parked and the next independent case starts.
- Progress is saved after each feature group.
- No main database, no real emails, no outside calls, no unrelated modules; nothing accepted or published.
- Group supervision scope restriction, institution access to own supervisory actions, the formula start date and supervisor-only AML/CFT applicability all stay as decided.

## AML/CFT portfolio access (authorised 14:02 UTC, this draft only)

The page refuses a prudential analyst with cross-domain viewing rights, while the system still returns the portfolio data to that account. The page and the server will be brought to one rule:

- Cross-domain viewing stays where it is explicitly authorised; no permission is added and no legitimate permission is removed.
- Regulator and institution scope is enforced by the server for the report and for its export.
- A direct call from an account without the right is refused, and this is proven with a negative test for the analyst, an institution user and a signed-out caller.
- The first step is to confirm which rule each side applies today, so the fix aligns them rather than guessing.

## Risk to the 45/45 target

Steps 4 and 5 need new policy content authored and independently approved on screen. If they do not fit in the time, the cases depending on them stay Partial and are reported as such.

## Technical details

- Checkpoint: `.lovable/reviews/m10-m11-checkpoint.md`; last commit `c4ac0eb54`; harness `/tmp/browser/m1011`.
- Assessments: `e76f126d...` (package 1.0, Moderate) and `5e37a4fa...` (package 1.1, Severe).
- Step 2 is a server-side check in the schedule decision command plus an inline message in `AmlRiskMonitoringPanel.tsx`, recorded as a migration in this draft only.
- Step 4 follows `e2e/cert-v2/support/policyAuthoring.ts` for the screen order.
- Tests cover migrations 0157-0167 rules that decide what the app allows or computes.
- Portfolio: `supervisory_portfolio_report` and `supervisory_portfolio_export` accept `aml_supervision.view` or `supervisory_spine.view`; the page gate accepts AML view only. Confirm the intended predicate against the existing cross-domain supervisory route predicate before changing either side.
- Numbering: compare `drizzle/migrations/meta/_journal.json` here with the main project's journal read-only; reconciliation follows the draft migration-history repair procedure and is written up, not run.
