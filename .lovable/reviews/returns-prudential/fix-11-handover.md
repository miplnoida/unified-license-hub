# Fix 11 (PFMI assessments, PRU-24) - parked 2026-12-11, not finished

## Done in this draft
- Migration `0112_pfmi_assessment_approval` applied to the draft (submit for approval, approve, return, follow-up actions through
  `prudential_action_issue_internal`, write guards, operator field guard, due-date change rule, one open assessment).
- Before-bodies saved in `before-0112/`.
- Screen: `PfmiAssessmentWizard.tsx` (Submit for approval, Approve / Return with reason box, read-only while pending, unlinked warning,
  follow-up list), `usePaymentSystems.ts` (approve/return hooks, refusal wording), `prudentialAssessmentRules.ts` helpers,
  `PaymentOperatorProfile.tsx` status label, new test file `src/test/pfmiApprovalRules.test.ts` (NOT yet run).
- `verify-fix11.sql`: Section 0 read-only (0a-0h); Section 1 rolled back, 45 lines, no "NOT REFUSED"
  (`verify-fix11-output-2026-12-11.txt`).
- `fix-11-fixtures.sql` applied to the draft (principles list, 4 applicable principles for money service businesses, one linked
  operator, "manage payment oversight" for the QA-F1 returns officer).
- Browser, passed: operator created and edited in the normal screen; assessor rated and submitted two assessments; assessor's own
  Approve refused with the plain message; unlinked warning shown; second officer returned with a reason; assessor saw the reason,
  corrected and resubmitted. See `browser-fix11-partial-2026-12-11.txt`.

## Open fault found at the stop
- On the pending screen the second officer sees "Submitted for approval by name unavailable": the name lookup (`profile_names`
  via `fetchProfileNames`) returned no name for the submitter for this persona. Not investigated. The earlier lookup
  (`resolve_user_display_names`) also failed for these personas because it requires a legacy staff role row.
  Decide: fix the lookup access for payment-oversight staff, or show the name from a server field.

## Not done
- Browser: second officer's Approve (linked and unlinked operator), follow-up list on screen, register level, actions screen,
  view-only officer sees no buttons. Script ready: `/tmp/browser/fix11/officer_approve.py` (lost if the sandbox restarts).
- Draft data state: QA-F11 Remittance Services and QA-F11 Card Switch each have one assessment PENDING APPROVAL.
- API negatives as a signed-in user: direct insert/update/delete on `pfmi_assessments`, `pfmi_assessment_principles`; direct change
  of the operator's compliance level; internal routines.
- Action-coverage check for the new buttons; typecheck entry after the last screen edit; full unit run vs the baseline of 9 failures.
- `rollback-0112.sql`, `before-0112/README.txt`, review note `fix-11-pfmi-approval.md`, `drizzle/AGENTS.md` rule.

## Differences from the approved plan (to report)
- The proposed overall rating is NOT stored at submission (it would show as a result on the operator's assessment list); it is
  recorded in the history event and shown on screen as "Proposed", and stored only at approval.
- `prudential_action_issue` now refuses source `pfmi_assessment` by hand (only an approval opens PFMI follow-ups).
- No `prudential_supervision.approve` permission exists in this draft's permission list, so the "OR approve" branch (server and
  screen) can match nobody here; only "manage payment oversight" holders and Super Administrators can approve. Section 0g checks the app.
- Last assessment date on the operator now uses the regulator time zone date (was the database date).
- The status rule on `pfmi_assessments` was added NOT VALID without first seeing the app's status values (Section 0a lists them).

## Follow-ups noted
- `enterprise_supervisory_overview` "in progress" count does not include pending assessments.
- No screen control to change a supervisory action's due date with a reason.
- Approve click is sent twice by the screen when refused (seen in the network log); refusal is harmless but unexplained.
