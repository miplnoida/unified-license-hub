# Fix 11 of 12 — PFMI assessments (PRU-24)

Completed assessments are not changed. No assessment, principle rating, operator or supervisory action row is rewritten by this fix.

## What I found (read in this draft)

- `pfmi_complete_assessment` lets one officer with `edit` or `workflow_action` finish the assessment. In the same step it sets the assessment to `completed`, works out the overall rating and writes the operator's compliance level and last assessment date.
- `pfmi_save_principle` needs `edit`, and nothing records or compares who rated with who completes.
- There is no approval step: the only statuses in use are `in_progress` and `completed`, and no routine approves or returns.
- `pfmi_assessments` and `pfmi_assessment_principles` each carry a write rule (`pfmi_assess_write`, `pfmi_ap_write`) that lets anyone with `edit` insert, change or delete rows directly, skipping the routines and the audit.
- The operator register is saved straight from the browser (`useSaveOperator`), and its write rule lets an `edit` holder set the operator's compliance level and last assessment date directly.
- Partly/not observed principles open nothing. The only consequence is one notification when the overall result is partly or not observed.
- Supervisory actions accept a fixed list of origins that has no PFMI entry, and the normal "issue action" routine checks the caller's institution scope, which a payment-oversight approver may not hold.
- `pfmi_start_assessment` refuses a second assessment only while one is `in_progress`.
- Screen: "Save principle", "Save & next" and "Complete assessment" are plain buttons carrying only a `data-rbac="prudential_supervision.edit"` label; the status badge shows the raw status; inputs lock only when `completed`.
- `can_act_on_payment_oversight(uid,'approve')` passes for a Super Administrator, `prudential_supervision.approve` or `prudential_supervision.manage_payment_oversight`.
- This draft has no payment operators and an empty PFMI principles list, so testing needs example data.

## What changes

1. **Submit for approval.** `pfmi_complete_assessment` (same name, same arguments) now only submits: every applicable principle must have a regulatory rating, the status becomes `pending_approval`, the proposed overall rating and summary are stored, and the submitter and time are recorded. The operator is not touched.
2. **Approve.** New routine `pfmi_approve_assessment`. Allowed only through `can_act_on_payment_oversight(uid,'approve')`, only when `pending_approval`, and only for a different officer (see the open question). It sets `completed`, recalculates the overall rating from the stored ratings, updates the operator's compliance level and last assessment date, and sends the existing non-observance notification.
3. **Return.** New routine `pfmi_return_assessment` with a required reason (at least 10 characters). Same permission and different-officer rule. Status goes back to `in_progress`; the reason, who returned it and when are kept and shown to the assessor.
4. **Follow-up actions.** On approval, each principle rated partly observed or not observed opens one supervisory action for the operator's linked institution, issued in the approver's name and linked back to that principle. Where the operator has no linked licensed institution, nothing is opened and the principle and the assessment history record "no action could be opened: operator not linked to a licensed institution".
5. **Routines only.** Direct inserts, changes and deletes on assessments and principle ratings are refused for signed-in users. On the operator register, the compliance level and last assessment date can no longer be set from the browser; every other operator field saves as today.
6. **Ratings frozen while pending.** Principle ratings cannot be saved while `pending_approval` or `completed` (already the server behaviour for anything not `in_progress`; the screen now follows it).
7. **One open assessment.** Starting a new assessment is refused while another is `in_progress` or `pending_approval`.

## Screen (PFMI assessment)

- "Complete assessment" becomes **Submit for approval** (GuardedButton, `prudential_supervision.edit`). "Save principle" and "Save & next" become GuardedButtons on `prudential_supervision.edit`.
- While pending: inputs are read-only, a notice shows who submitted and when, and **Approve** and **Return** appear for `prudential_supervision.manage_payment_oversight` or `prudential_supervision.approve`. Return opens a reason box; the reason is required.
- After a return: the reason, who returned it and when are shown above the conclusion; the assessment is editable again.
- After approval: who approved and when, and a list of the supervisory actions opened (or the "no action could be opened" note) per principle.
- Status badge shows plain words: In progress, Pending approval, Completed.
- The operator profile's assessment list and the oversight heat map keep reading `completed` only, so a pending assessment never shows as an operator's result.

## Decisions

Both questions are answered; see Decisions (different officer: everyone involved; due dates: 30 / 90 days by severity, later changes need a reason and cannot be in the past).
