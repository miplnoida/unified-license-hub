# Approved changes (these replace the matching parts of the earlier sections)

## 1. Browser writes to actions and stress events — searched, none found

Searched `src/` for insert, update, delete and upsert on both tables, single-line and multi-line, and for generic table helpers.

| Place | What it does | Write from the browser? |
|---|---|---|
| `usePrudentialSupervision.ts` action lists, institution profile, history drawer, `useExaminations.ts` findings, `HistoricalExaminationFinding.tsx`, `useMySupervisoryActions` | Read actions | No, read only |
| Create action dialog / `useCreateAction` | Calls `prudential_action_issue` | No, owner-rights routine |
| `useUpdateAction` | Calls `prudential_action_update` | No, owner-rights routine |
| Action drawer and Findings panel | Call `close_prudential_action`, `review_prudential_action_response` | No, owner-rights routines |
| My supervisory actions | Calls `submit_prudential_action_response` | No, owner-rights routine |
| Stress lists on the institution profile, history drawer, `useStressEvents` | Read stress events | No, read only |
| `useEvaluateStressForReturn` and the "Evaluate stress" button | Calls `evaluate_stress_indicators_for_filing` (owner-rights routine that records the events), then `prudential_stress_event_acknowledge` for each new event | No direct write; the automatic acknowledge call is removed in this fix |

Result: no screen writes to either table directly, so nothing has to be moved and the guards break no screen. Trusted backend functions: `evaluate-return-prudential` sets the old flag (removed in this fix); `generate-supervisory-ai-analysis` only reads. The check is repeated in `verify-fix07.sql` as a signed-in user: Evaluate stress, issue, update, respond, review and close all still work with the guards on.

## 2. Reminders never skip a missed day

- Stages are 1, 7, 14 and 30 days after the due date.
- Each run sends, per action, the highest stage reached that has not been sent and that is higher than any stage already sent for that due date. At most one reminder per action per run. Lower stages that were missed are not sent afterwards.
- Never while a response is awaiting review; the stage is sent on a later run if the action is reopened.
- Sent stages are kept in a small new list (action, due date, stage, time), unique per action, due date and stage, with no access from the app. Action records are not written by the reminder run. A changed due date starts the stages again.
- Consequence to know: on its first run, every action already overdue and not awaiting review gets one reminder for the stage it has reached. Section 0 of `verify-fix07.sql` lists how many that would be in your app.

## 3. Reminder days in the regulator time zone

Days late = today in the regulator time zone (`returns_local_today()`, the Fix 3 setting, default America/Jamaica) minus the due date. The overdue and breach sweeps keep the database date, which this fix does not change; the difference (a few hours around midnight) is recorded as a follow-up in the review note.

## 4. Section 0 query: staff who lose Accept

`verify-fix07.sql` Section 0, read-only and clearly labelled, lists active staff who today can review action responses (any of prudential `workflow_action`, `edit`, `manage_remediation`, through an active role) but do not hold `prudential_supervision.manage_remediation`. After this fix they can no longer accept a response; rejecting is unchanged. Super Administrators are excluded from the list.

## 5. Plan completion: the actual values

Read from the server definitions. This draft holds no examinations or assessments, so values stored in your app cannot be seen from here; Section 0 lists each value in use there with its count, for plan-linked records.

**Examinations** use the column `stage`, not status (my earlier wording was wrong). The stage routine allows exactly these: planned, scoping, pre_exam_request, fieldwork, exit_meeting, draft_report, management_response, final_report, remediation, closed, cancelled.
- Finished: `closed`, `cancelled` (the only two with no way forward).
- Still open: all others, including `final_report` and `remediation`.

**Linked assessments** (`supervisory_assessment.status`) allow exactly: draft, submitted, reviewed, returned_for_revision, approved, closed, superseded.
- Finished: `approved`, `closed`, `superseded`.
- Still open: draft, submitted, reviewed (waiting for approval), returned_for_revision.

Any value outside these lists is treated as open, so an unknown value blocks completion rather than passing silently, and the refusal message names it.

**AML/CFT plans are left as they are.** The plan routine is shared by all supervision domains, and AML/CFT development is frozen. The new refusal applies to every plan whose domain is not AML/CFT; AML/CFT plans keep today's behaviour. This is listed as a follow-up for a separate owner instruction.

## Evidence rule clarification (from the issuer decision)

An evidence file stored against the action counts as "the institution has submitted evidence" even when the response was never finally submitted.
