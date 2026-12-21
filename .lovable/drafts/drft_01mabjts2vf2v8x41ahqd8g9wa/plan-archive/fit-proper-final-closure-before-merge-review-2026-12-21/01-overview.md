# Fit & Proper final closure before merge review

This chat is in plan mode, so nothing can be changed until this plan is approved. On approval the work starts at once and runs without further check-ins. Target: 20-30 minutes.

## What was confirmed just now

- Declaration invitations can be read, created and updated only by people holding one of five older base staff types (super admin, admin, supervisor, analyst, licensing officer). Fit & Proper permissions and regulator coverage are not considered at all, so the rule is both too narrow (a pure Fit & Proper role is refused) and too wide (any staff member of those types, any regulator).
- The Add Member list on both committee screens loads every profile in the system, including applicants and staff of other regulators. The server already refuses ineligible people.
- The test application APP-QA-FP-0001 is still "submitted"; one licence exists in this draft's data.

## Steps

1. Declaration invitation access
   - Replace the three invitation rules with one shared check: the person holds the Fit & Proper permission for the action (view for reading, the declaration/initiation permission for creating and updating) and covers the regulator of the individual or assessment the invitation belongs to. Super Admin keeps full access.
   - No role is granted to anyone; existing invitation rows are untouched.
   - Make the invitation notice function apply the same check.
   - Retest on screen as the single-role Fit & Proper Officer: create an invitation, see it in the tracker, confirm the notice is queued as QA-origin and suppressed. Negative check: the other-regulator officer sees and creates nothing.

2. Actual final licence approval
   - Using the existing test application, confirm all Fit & Proper gates and other mandatory gates (forms, payment and finance verification, workflow level) are satisfied, completing any missing one through its normal screen with the existing test sign-ins.
   - Press the final approval on screen as the authorised approver (not the filer).
   - Verify what was saved: application status, approval action, workflow completion, licence and institution records, each created exactly once; repeat the approval attempt to confirm it is refused and creates no duplicate.
   - If a non-Fit & Proper gate cannot be satisfied within the time limit, it is recorded as a limitation rather than bypassed.

3. Add Member list
   - New read-only lookup that returns only active internal staff authorised for the selected committee's regulator, using the same eligibility test the server applies when adding a member.
   - Both committee screens use it in place of the all-profiles list. The server-side refusal stays as is.
   - Retest: list for a QA-B1 committee shows only eligible QA-B1 staff; an applicant and an other-regulator officer are absent.

4. Regression and build
   - Run the Fit & Proper test suites plus tests for the touched screens, and check the latest build result.
   - Add one small test for the member-eligibility list and one for the invitation access rule.

5. Merge review of all Fit & Proper changes (0132 onward)
   - Check each change is additive and replayable in order, that no existing record is rewritten, and list every access rule that became tighter or wider, with who is affected in the app after acceptance.
   - Flag anything in the app's existing records that would behave differently (for example Fit & Proper records with no regulator, older committees).

6. Concise final report: functional completion, remaining limitations, merge readiness. Tracker updated.

## Safeguards (unchanged)

No merge, publish or deploy. No real emails or external screening calls. No change to example data, AML/CFT, or unrelated modules. Existing test sign-ins and records are reused; no new accounts. Accepting the draft later brings the structural changes into the app automatically; this draft's test data never moves.

## Technical details

- One new additive migration (0141): helper `fp_invitation_access(user, individual_id, assessment_id, action)` built on `fp_staff_covers_individual` / `fp_staff_covers_assessment` and the permission check; drop and recreate the three `declaration_invitations` policies to call it; new `fp_committee_eligible_members(committee_id)` (security definer, caller must be able to manage or read the committee) reusing the predicate inside `fp_committee_member_add`.
- `supabase/functions/fp-declaration-notify/index.ts`: authorise through the same helper.
- `src/pages/fpa/FpaCommittee.tsx`, `src/pages/admin/FpCommittees.tsx`: replace the `profiles` queries with the new lookup via `fpGovernedOps.ts`.
- Browser checks with Playwright at http://localhost:8080 under /tmp/browser/fp3.
