# Fix 7 of 12 — Prudential actions, plans and stress events

No business rows change. One new migration (`0106_prudential_actions_plans_stress`), a rollback script and a review note under `.lovable/reviews/returns-prudential/`.

## What I found (read from the current routines and screens)

| Item | Found | Confirmed |
|---|---|---|
| PRU-11 closing | Three routines can close an action and each uses a different rule. `close_prudential_action` checks evidence only when the action is flagged "evidence required", has no institution scope check, no check on who issued the action and no check that the action is still open, so a cancelled action can be closed again as completed. `prudential_action_update` checks scope but never checks evidence. `review_prudential_action_response` completes the action on Accept with no scope check, no issuer check and no open-state check, and accepts when any earlier response exists. The table's update rule lets anyone holding prudential edit or workflow rights change status directly, with no institution scope. | Yes |
| PRU-25 plans | `supervisory_plan_lifecycle` allows ACTIVE to COMPLETED with no look at the plan's examinations (`examinations.plan_id`) or linked assessments (`supervisory_plan_assessment`). | Yes |
| PRU-26 daily sweeps | Already in place since Fix 1: one daily job runs the overdue and breach sweeps, and both routines are service role only. Nothing more to schedule for the sweeps themselves. | Already done |
| PRU-27 reminders | `notify_overdue_prudential_actions` sends for every action past its due date on every run, including actions waiting for the supervisor's review. In this draft no job calls it; I can't confirm from here whether your app has one. | Yes |
| PRU-23 stress events | `prudential_stress_event_acknowledge` asks only for view rights and stores a yes/no flag with no person or time. Two places set that flag by themselves: the return evaluation function after it sends the notice, and the "Evaluate stress" button on the institution page. The Stress tab has no Acknowledge button and no acknowledged column. Anyone with prudential edit or configuration rights can also write stress events directly. No count or queue reads the flag, so totals do not move. | Yes |
| Item 6 refresh | Submitting a response refreshes the supervisor lists but not the institution's own "My supervisory actions" list. | Yes |

## What will change

1. **One closure rule.** A new `prudential_action_close_check` decides every closure and is called by all three routines. It refuses when: the action is already completed, waived or cancelled; the person is outside the institution's scope or lacks the closing permission; the person issued the action and is completing or waiving it, or is cancelling it after the institution has responded or submitted evidence (Super Administrator excepted); or, for "completed" on an action that requires evidence, the latest institution response has not been accepted. Refusals return a clear message. Direct writes to actions from the app's signed-in role are refused by a guard; the app already uses the routines only, so no screen changes behaviour.
2. **Plan completion.** Completing a plan is refused while any examination on the plan is at a stage other than closed or cancelled, or any linked assessment is not approved, closed or superseded. The message names how many are open. Cancelling a plan is unchanged. AML/CFT plans keep today's behaviour because of the freeze.
3. **Daily job.** The existing daily job keeps running the two sweeps and then runs the reminder routine, still one run per day. No new job.
4. **Reminders.** Stages at 1, 7, 14 and 30 days past the due date, counted in the regulator time zone. Each run sends the highest stage reached and not yet sent, at most one per action per run, and never while a response is awaiting review.
5. **Stress events.** Acknowledging requires `prudential_supervision.edit` within the institution's scope, records who and when, and refuses a second acknowledgement. The two automatic markings are removed, so a new event stays unacknowledged. The Stress tab gets an "Acknowledged" column showing the supervisor's name and the time, and an Acknowledge button (GuardedButton, `prudential_supervision.edit`) on unacknowledged events. Events marked by the old automatic step count as unacknowledged and carry the note "Marked automatically by the previous system; no supervisor review recorded." Direct writes to stress events from the app's signed-in role are refused.
6. **Refresh.** After an institution submits a response, "My supervisory actions" reloads by itself.

## Checks

- Server checks in one rolled-back transaction (`verify-fix07.sql`): each closing path refused for issuer, out-of-scope, already closed and unaccepted evidence; accepted path succeeds; direct write refused; plan completion refused then allowed; reminder days 0, 1, 2, 7, 14, 30, 31 and the awaiting-review pause; acknowledgement by view-only refused, by edit recorded, repeat refused.
- Browser: Acknowledge on the Stress tab; institution response updating the list without reload; a closure refusal message in the action drawer.
- Typecheck and full unit run compared with the 9 known failures.
- The report will separate what was run from what was only scripted. No emails are sent.

## Decisions

Both answers are recorded in the decisions section: the issuer rule, and how earlier automatically marked stress events appear.
