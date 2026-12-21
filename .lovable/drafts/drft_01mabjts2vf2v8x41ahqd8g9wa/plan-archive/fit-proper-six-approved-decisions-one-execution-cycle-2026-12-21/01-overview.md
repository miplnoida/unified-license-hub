# Fit & Proper: six approved decisions, one execution cycle

Scope: this isolated draft only. No changes to your app's data, no real emails, no example-data file changes, no AML/CFT or unrelated modules, no merging or publishing. Target 60–90 minutes, no intermediate reports or routine confirmations.

## Order of work

1. Correct the tracker: T05-03-B moves from Pass to Fail (cross-regulator refusal failed).
2. Decision 1 – regulator isolation (everything else depends on it).
3. Decisions 3 and 4 – recusal and conditional voting (same committee screens and tally).
4. Decision 2 – Conditionally Fit at the licensing gates.
5. Decisions 5 and 6 – application search and committee management.
6. Browser retests, build, type check, automated tests, tracker update, commit, one consolidated report.

## What each decision becomes

**1. Regulator isolation**
- One shared server rule decides whether a staff member covers a record's regulator. It reads the staff member's authorised regulator list, so multi-regulator staff and Super Admin keep access.
- The regulator is always taken from the record itself (person, assessment, committee), never from what the caller sends.
- Applied to every Fit & Proper action: individuals, appointments, assessments, screening, findings, committees, votes, determinations, conditions, appeals, monitoring; and to the matching read rules.
- Today a staff account with no regulator on its profile sees every regulator's records; that gap is closed. Records with no regulator stay with Super Admin and all-regulator staff.

**2. Conditionally Fit**
- Each condition is marked either "must be met before licensing" or "ongoing".
- One authoritative rule: Conditionally Fit allows approval when every before-licensing condition is satisfied or waived; any outstanding one blocks. Ongoing conditions never block and stay active, linked and monitored.
- The application card, the approval banner, final approval and the post-licence check all call that one rule.
- Conditions that already exist keep today's blocking behaviour (treated as before-licensing) so nothing is silently loosened.

**3. Recusal**
- A member (or the committee chair/supervisor on their behalf) records a recusal for a specific case with a mandatory reason; kept as permanent history with who and when.
- A recused member cannot vote, and is left out of quorum and percentage counts.
- The configured minimum quorum is unchanged: if the remaining members cannot reach it, the decision cannot be taken and the screen says so.
- Recusal is refused after the member has voted or after the decision is frozen.

**4. Conditional voting**
- "Approve with conditions" counts as favourable toward the threshold.
- It requires proposed conditions and a rationale; both are stored in the frozen tally.
- A determination cannot be finalised until each proposed condition is either adopted as a condition or declined with a reason.

**5. Application search**
- A dedicated, narrow search for Fit & Proper Officers: reference, applicant name and status only, limited to their authorised regulators and to applications eligible for linking.
- No general application-management access is granted. Linking re-checks the same scope on the server.

**6. Committee management**
- Fit & Proper Supervisors can create and manage committees and members within their authorised regulators.
- Existing separation-of-duties checks and audit entries stay as they are.

## Retests (affected cases only)

- T05-03-B: other-regulator officer refused on read and on every write; same-regulator officer and Super Admin succeed.
- T05-04-A completed, including the committee Assign button clicked on screen and confirmed saved.
- Committee case: recusal, conditional vote, frozen tally, determination.
- Licensing gates: Conditionally Fit with outstanding before-licensing condition (blocked), satisfied (allowed), ongoing only (allowed); card and banner agree.
- Officer application search and link; Supervisor committee creation; cross-regulator refusals for both.

## Final report

All 18 cases (isolated-draft result kept separate from main-environment result), the six decisions as implemented, remaining blockers, affected files and database changes.

## Note on accepting this draft later

The changes to how data is structured, and the new permission given to the Fit & Proper Supervisor role, reach your app only when this draft is accepted. The draft's test records never move.

## Technical details

- New migrations from `0135` via the migration tool; additive only (nullable/defaulted columns, new tables, `CREATE OR REPLACE` routines).
- `fp_actor_covers_regulator(_regulator uuid)` built on the existing `sec_user_regulators` / `sec_actor_covers_regulators`; `fp_regulator_visible` re-pointed to it (removes the "profile regulator is null ⇒ all" branch); `can_act_on_fp`, `can_read_fp_assessment`, `can_read_fp_individual`, `can_read_fp_licensee` gain the regulator test; each `fp_*` write routine calls a shared `fp_require_regulator_scope(record regulator)`.
- `fp_conditions.pre_licensing_required boolean` (default false, backfilled true for existing rows); shared `fp_determination_permits_licensing(...)` used by `application_fp_readiness`, `check_decision_gates`, `post_license_fp_satisfied`.
- `fp_committee_recusals` (assessment, committee, member, reason, recorded_by, recorded_at; append-only, no client write rule) + `fp_committee_recuse`; `fp_check_committee_vote`, `fp_record_committee_decision` and `src/lib/fp/committeeTally.ts` exclude recused members; snapshot `tally` records them.
- `fp_committee_votes.proposed_conditions jsonb`; `fp_committee_cast_vote` validates; `fp_check_determination_finalize` enforces adopted/declined.
- `fp_application_search(_q text)` (owner-rights, `fit_and_proper.create` + regulator scope, minimal columns); `fp_assessment_initiate_for_application` re-checks.
- `fit_and_proper_committee` create/edit granted to the Fit & Proper Supervisor role; `fp_committee_*` routines regulator-scoped.
- Screens: `FpaCommittee.tsx`, `AssignCommitteeCard.tsx`, `FpaAssessmentWorkspace.tsx`, `FpConditionsPanel.tsx`, `FpaInitiation.tsx`, `ApplicationFitAndProperPanel.tsx`, committee admin page.
- Tests: extend `fpRegisterAndCommittee.test.ts`, `fpApplicationLinkAccess.test.ts`; add regulator-scope and licensing-rule tests. `drizzle/AGENTS.md` gains one rule per new server boundary.
