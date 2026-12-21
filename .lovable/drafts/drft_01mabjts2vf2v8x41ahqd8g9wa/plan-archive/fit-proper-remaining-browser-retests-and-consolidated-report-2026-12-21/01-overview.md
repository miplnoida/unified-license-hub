# Fit & Proper: remaining browser retests and consolidated report

## Goal
Finish the on-screen verification of the six approved decisions in this draft, complete T05-04-A, and deliver one consolidated report for all 18 Fit & Proper test cases with a clear statement on readiness for merge review. Target: 45–60 minutes.

## Accounts
- Add two new test sign-ins in this draft only, each with exactly one role and the QA-B1 regulator:
  - Fit & Proper Officer (single role)
  - Fit & Proper Supervisor (single role)
- Both use `@qa.olras.invalid` addresses, which are already proven to be blocked from real email delivery. Email blocking is re-confirmed for both before any notifying action.
- The existing personas stay untouched: two committee members, the other-regulator officer, the applicant, and the earlier officer and supervisor (kept only for steps that need their extra role, never for the tests below).
- The three `@mishainfotech.com` accounts are not used; the shared certification password is not needed.
- A third regulator assignment is added to one test officer only for the multi-regulator check in step 6, then removed.

## Verification steps (all through the browser as signed-in users)
1. Supervisor committee creation and Assign: the single-role supervisor creates a committee for QA-B1, adds members, and assigns a case; a committee for another regulator is refused.
2. Recusal, quorum and voting restrictions: a member recuses with a reason; the recused member cannot vote; quorum and percentage exclude them; the configured quorum is not lowered and a shortfall is shown.
3. Conditional voting: "approve with conditions" requires proposed conditions and rationale and counts as favourable; at determination each proposed condition must be adopted or declined with a reason before it can be finalised.
4. Conditionally Fit licensing gates: with a "must be met before licensing" condition open, the application card, banner and final approval all block; once it is met they clear; an ongoing condition does not block.
5. Officer application search and linking: the single-role officer finds an application by reference and applicant name within QA-B1 only, links a case, and cannot find another regulator's application.
6. Regulator isolation and multi-regulator access: the other-regulator officer sees and can change nothing on the Fit & Proper screens; an officer authorised for two regulators sees both and nothing else.
7. Legacy committees with no regulator: confirm what non–Super Admin staff can see of them; if member names, votes or case details are exposed across regulators, restrict them and retest.
8. T05-04-A: run the remaining steps to completion and record the result.

## Fixing
- Any confirmed defect is fixed at once and only the affected steps are retested. Database changes are recorded as new numbered changes after 0138, additive only.
- If anything is changed, the build check and the related automated tests are re-run.
- No unrelated enhancements, no repeat of unaffected cases.

## Deliverables
- Test tracker updated: every affected case status, with isolated-draft results kept separate from main-environment results.
- One consolidated report in chat covering all 18 cases, defects fixed, remaining blockers, files and database changes touched, and whether Fit & Proper is functionally complete and ready for merge review.

## Safeguards (unchanged)
- No changes to your app's data, no example-data file changes, no real emails, no outside screening calls, no AML/CFT changes, no merging, publishing or deployment.
- Test accounts and records stay in this draft's data and never move to the app. If the draft is later accepted, only the recorded structural changes are carried over.

## Technical details
- New personas are created through the draft's local auth admin endpoint (no email sent), profiles set to regulator `7ddec9a7-…` (QA-B1), one row each in `sec_user_roles` granted as the draft super administrator.
- Browser runs use Python Playwright against `http://localhost:8080`, one script folder per step under `/tmp/browser`, with persisted rows read back via read-only queries as evidence.
- Step 7 inspects `fp_committees` rows with `regulator_id IS NULL` and their members, votes and decision snapshots under the 0135/0136 policies; any tightening goes into migration `0139`.
- Step 4 exercises `fp_licensing_outcome`, `application_fp_readiness`, `check_decision_gates` and the application panel together on the Yvonne Charlemagne case.
- Tracker file: `.lovable/reviews/functional-tracker.md`.
