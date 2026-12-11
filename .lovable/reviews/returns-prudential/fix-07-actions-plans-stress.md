# Fix 7 of 12 — Prudential actions, plans and stress events

Migration `0106_prudential_actions_plans_stress` (applied in this draft only). Rollback `rollback-0106.sql`, earlier routine bodies in `before-0106/`. No business rows change. Accepting the draft applies the migration to the app, including the changed command of the one daily job.

## What was found

| Item | Found |
|---|---|
| PRU-11 | Three routines could close an action with three different rules: no issuer check anywhere; no institution scope in `close_prudential_action` and `review_prudential_action_response`; no evidence check in `prudential_action_update`; a cancelled action could be closed again as completed; Accept worked whenever any earlier response existed. The table's update rule had no institution scope. |
| PRU-25 | `supervisory_plan_lifecycle` allowed ACTIVE to COMPLETED without looking at the plan's examinations or linked assessments. |
| PRU-26 | Already in place since Fix 1 (one daily job, sweeps service role only). In this draft `notify_overdue_prudential_actions` was executable by signed-in users; it is now service role only. |
| PRU-27 | The reminder routine sent for every overdue action on every run, including actions awaiting review. No job ran it in this draft. |
| PRU-23 | Acknowledging needed only view rights and stored a yes/no flag. The return evaluation function and the "Evaluate stress" button set that flag by themselves. No Acknowledge button existed. |
| Item 6 | A submitted response did not refresh "My supervisory actions". |
| Browser writes | None: every screen uses the governed routines; both tables are only read from the browser. |

## What changed

- **One closure rule** `prudential_action_close_check` (service role only), called by all three routines. Refuses: already closed; no `prudential_supervision.manage_remediation`; institution outside scope; issuer completing or waiving; issuer cancelling once a response or a stored evidence file exists; completion of an evidence-required action unless the latest response was accepted. Super Administrator is exempt from the permission, scope and issuer rules, not from the evidence rule.
- **Review**: reviewer must cover the institution; a closed action cannot be reviewed; only a response still awaiting review can be decided. Reject keeps its permission list.
- **Audit**: `close_prudential_action` now also writes the audit record (who, when, reason) for every closure, in addition to the action history.
- **Write guards** on `prudential_actions` and `prudential_stress_events` refuse the signed-in role; existing read/write rules are left in place.
- **Plans**: completion refused while an examination on the plan is at a stage other than `closed`/`cancelled`, or a linked assessment is not `approved`/`closed`/`superseded`; the message gives counts and the open values. AML/CFT plans unchanged.
- **Reminders**: stages 1, 7, 14, 30 days late in the regulator time zone (`returns_local_today()`); each run sends the highest stage reached and not yet sent, at most one per action; never while awaiting review; stages kept in `prudential_action_reminders` (no app access); a changed due date starts again.
- **Daily job** `prudential-action-status-daily` (same time, 1 run per day): the two sweeps, then the reminders.
- **Stress events**: `acknowledged_at` / `acknowledged_by` added (no backfill); acknowledging needs `prudential_supervision.edit` in scope, is recorded and audited, and is refused a second time; the old flag is left untouched and no longer set by anything. `prudential_stress_event_acknowledgers` returns the acknowledger's name under the same read rule as the events.
- **Screens**: Stress tab "Acknowledged" column (time and name), Acknowledge button (`GuardedButton`, `prudential_supervision.edit`), legacy note; "My supervisory actions" reloads after a response; the action drawer's Accept and Confirm buttons are now `GuardedButton` on `prudential_supervision.manage_remediation` (the permission the server enforces); plan refusal shown in plain words.
- **Backend function** `evaluate-return-prudential` no longer sets the old flag (deployed in this draft).

## Plan completion: values confirmed

- Examinations use `stage`. Allowed by `examination_transition_stage`: planned, scoping, pre_exam_request, fieldwork, exit_meeting, draft_report, management_response, final_report, remediation, closed, cancelled. Finished: closed, cancelled.
- `supervisory_assessment.status` constraint: draft, submitted, reviewed, returned_for_revision, approved, closed, superseded. Finished: approved, closed, superseded.
- This draft holds no examinations or assessments; Section 0d lists the values stored in the app.

## Verification

**Run — server, one rolled-back transaction** (`verify-fix07.sql` Section 1, output `verify-fix07-output-2026-12-11.txt`, 60 lines, no "NOT REFUSED"):
- A1–A29 closure rule through all three routines: issuer complete/waive refused; issuer cancel before response allowed and audited; closed action refused; issuer cancel after response and after an evidence file only refused; issuer accept refused; reviewer without manage_remediation refused; out-of-scope accept, reject and cancel refused; another officer accepts and cancels; evidence rule incl. rejected-then-accepted response; Super Administrator exception and its limit.
- B1–B7 plan completion: refused at fieldwork/draft, remediation/reviewed, closed/reviewed; allowed at closed/approved; AML/CFT plan and cancellation unchanged.
- C1–C7 reminders: days 0, 1, 2, 7, 9, 14, 30, 31, awaiting review and closed; second run sends 0; reopened action gets its stage; moved due date restarts; time zone shown.
- D1–D11 stress events: Evaluate stress leaves the event unacknowledged; view-only and out-of-scope refused; recorded with person and time; repeat refused; auto-marked event acknowledged once; audit rows; names only for staff who can read the institution.
- E1–E4 grants, reminder list access, guards installed.

**Run — browser, test Super Administrator** (`browser-fix07-stress-tab-2026-12-11.txt`, `browser-fix07-direct-writes-and-refusal-2026-12-11.txt`): Stress tab shows both events as not acknowledged, the note only on the auto-marked one; Acknowledge on each shows time and name, survives reload, 2 audit rows; completing an evidence-required action in the drawer shows the refusal and the action stays open.

**Run — negative access checks as a signed-in user**: direct update, insert and delete of an action, direct update of a stress event, the closure-check routine, the reminder routine and the reminder list are all refused (403).

**Run — unit**: `stressEventAcknowledgement.test.ts` (states and plan refusal wording), `mySupervisoryActionsRefresh.test.tsx` (response reloads the institution list).

**Not run / only scripted**
- The write guard triggers themselves: in this draft the signed-in role has no write privilege on either table, so the grant refuses first (same limit as the Fix 1 guard). Section 0h shows whether that is also true in the app.
- Item 6 in the browser as an institution user (see PRU-37); covered by the unit test only.
- Acknowledge as a non-administrator in the browser; covered by server checks D3–D5.
- The scheduled start of the daily job, and delivery of any notice. No emails were sent.
- `rollback-0106.sql` was written, not executed.
- Section 0 of `verify-fix07.sql` against the app.

## Before accepting — Section 0 of `verify-fix07.sql` (read-only)

- 0a staff who can review responses today but lack `manage_remediation` (they keep Reject, lose Accept and closing). In this draft's role set that is the "Prudential Analyst" role.
- 0b stress events carrying the old flag with no supervisor record.
- 0c reminders the first run will send (one per already-overdue action, highest stage reached).
- 0d stored examination stages and assessment statuses on plans; 0e active plans that could not be completed today.
- 0g roles holding prudential view; 0h direct write privileges of signed-in users; 0f (after accepting) the daily job command.

## Differences from the plan

- No separate mirror of the reminder-day list in the browser code: no screen uses it, so only the server check covers it.
- No code-to-message map for closure refusals: the server messages are already plain and are shown as they are.
- The drawer's Accept and Confirm buttons moved from a label to `GuardedButton` on `manage_remediation`, because the server permission for them changed in this fix.
- The stress acknowledgement refusal for a user without rights is shown as "You do not have permission to acknowledge stress events for this institution."

## Follow-ups (not changed in this fix)

- **PRU-37** In this draft no institution role holds prudential view, and the action read rule requires it, so "My supervisory actions" lists nothing for institution users. Check 0g in the app; a fix would add an institution read path without granting staff permissions.
- **PRU-38** `prudential_action_update` still accepts a `review_status` value in a non-closing edit. It cannot complete an action (the evidence rule reads the review records), but the field can be set without a review.
- **PRU-39** Closing an examination finding completes its linked action through the closure rule; the Close finding control is gated by the finding permission, so a user without `manage_remediation` now gets the refusal and the finding stays open.
- **PRU-40** The overdue and breach sweeps count days on the database date; reminders use the regulator time zone. A few hours' difference around midnight.
- **PRU-41** AML/CFT plans are exempt from the completion rule because of the freeze; needs a separate owner instruction.
- **PRU-42** `submit_prudential_action_response` and Reject keep their own permission lists.
- From Fix 6: the note that PFMI action duplicates are handled in Fix 11 still stands.
