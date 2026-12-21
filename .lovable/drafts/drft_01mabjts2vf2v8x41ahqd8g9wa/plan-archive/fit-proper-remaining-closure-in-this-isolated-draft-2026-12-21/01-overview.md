# Fit & Proper — remaining closure in this isolated draft

Scope: the eight points in your instruction, in this draft only, on the existing QA records (Marcia Felicien, Gregory Antoine, Leonard Baptiste, application APP-QA-FP-0001). The nine cases already passed are rerun only where a fix touches them. Target 90–120 minutes. An item with no progress after 20–30 minutes is recorded and the run moves on.

## Order of work

1. **Protect the application's linked-person routine.** Confirmed last run: it runs with owner rights, any signed-in user may call it, and it does not check the caller. It will refuse unless the caller may read that application (existing application read rule, which carries regulator and institution scope) or is a trusted backend caller. The other routines that call it internally keep working. No new permission is granted to any role. Check: authorised officer gets the result; the other-regulator officer and an unrelated applicant are refused.
2. **Application's Fit & Proper card.** Confirmed last run: the card reads a post-licence overview and says "Not required", while the licensing check for the same application reports one required person and a pass. The card will take its required count, linked people, determination status and gate state from the same source the approval gate uses, for pre-licence and post-licence applications alike. Check: card, gate and approval readiness agree for APP-QA-FP-0001.
3. **Conditions on the person's profile.** Seen once, cause not confirmed. First step is to reproduce it for Gregory Antoine and find why the profile tab is empty while the Conditions list shows the record; then correct the profile and confirm Conditions list, profile and case workspace show the same condition and status.
4. **Individual Register status.** Confirmed last run: all three show "Active", including the person found Not Fit and the one whose appointment was ceased. First step is to read the existing requirement and test-case wording for the register. Then show three separate facts per person — individual status, appointment status, current determination — from saved data, without rewriting stored individual statuses.
5. **Access.** Reproduce the supervisor's "Access Denied" on the institution's Fit & Proper page and the officer's empty application search, and compare each screen's gate with the rule the server enforces. Where the screen is stricter than the server, align the screen. Where the role genuinely lacks the permission, record it as a role-design decision for you rather than widening the role.
6. **Committee: creation rights, recusal, conditional vote.** Read the T05-04 test cases, the requirement text and the existing vote and committee routines. Implement only what they already call for and the server already supports or clearly specifies; anything they do not state is recorded as a business decision, not built.
7. **Date of birth.** Confirmed last run: stored 1978-04-12, shown as 21 Dec 2026. Correct the display to the stored date in yyyy-mm-dd and check other Fit & Proper screens that show the same field.
8. **Finish the cases.** Rerun the five Partial (T05-01-C, 03-C, 05-C, 06-A, 06-B), the Failed (06-C) and the three not rerun (01-B, 02-B, 03-B) through the browser as the right persona, with a read-back of saved data after each.

## Before finishing

- Latest build check, type check and the related automated tests; add a small test for each rule changed (linked-person access refusal, register status derivation, date display).
- Save all changes to the draft's history and confirm the save.
- Record isolated-draft results in the functional tracker in their own column, leaving main-environment results as they are.
- One consolidated report for all 18 cases: result, defects fixed, remaining defects and blockers, files touched, data-structure changes.

## Safeguards

- No change to your app's data, the example data file, unrelated modules or AML/CFT.
- No real emails or outside screening calls; no accepting, publishing or deployment.
- Data-structure changes are recorded so they reach your app only if you accept this draft.

## Technical details

- Item 1: new migration replacing `application_fp_gate(uuid)` with a caller check (`can_read_application`, service role and owner-rights internal callers exempt); callers `application_blockers`, `application_case`, `decision_gate_status` verified after the change. Add a rule line to `drizzle/AGENTS.md`.
- Item 2: `ApplicationFitAndProperPanel.tsx` currently calls `post_license_fp_overview`; `application_fp_readiness` returned `state PASS, required_count 1, basis explicit_application_fp_links` for the same application.
- Item 3: `FpaIndividualProfile.tsx` Conditions tab and `FpConditionsPanel.tsx` versus `FpaConditions.tsx`.
- Item 4: `fp_individuals.status`, `fp_individual_roles.is_current/effective_to`, current `fp_determinations`.
- Item 5: `EntityFitAndProperPanel.tsx`, Entity 360 section gate, application lookup in `FpaInitiation.tsx` (needs `application_management.view`).
- Item 6: `FpaCommittee.tsx`, `fp_committee_cast_vote`, committee create (`fit_and_proper_committee.create`).
