# Technical details

## Migration `0112_pfmi_assessment_approval` (via the migration tool; journal and snapshot recorded by it)

Additive only; `CREATE OR REPLACE` for existing routines so grants stay.

- `pfmi_assessments`: add nullable `submitted_by`, `submitted_at`, `approved_by`, `approved_at`, `returned_by`, `returned_at`, `return_reason`, `followup_summary jsonb`. Existing completed rows keep `completed_by`/`completed_at` and get no backfill. No status check exists today; add `CHECK (status IN ('in_progress','pending_approval','completed')) NOT VALID` after Section 0 confirms the values in use.
- `pfmi_assessment_principles`: add nullable `followup_action_id uuid` (references `prudential_actions`, `ON DELETE SET NULL`) and `followup_note text`.
- `prudential_actions_source_type_check`: replace with the same list plus `pfmi_assessment` (existing rows all satisfy it). `source_id` holds the principle-rating row id. Partial unique index on `(source_type, source_id)` for `pfmi_assessment` so one principle can never get two actions.
- Drop `pfmi_assess_write` and `pfmi_ap_write`; add `trg_pfmi_client_write_guard` on both tables (refuses `authenticated`/`anon`, same pattern as `trg_prudential_actions_client_write_guard`). Service role and owner-rights routines are unaffected.
- `trg_pso_pfmi_fields_guard` on `payment_system_operators`: for `authenticated`/`anon`, refuse an insert carrying a compliance level or last assessment date and an update that changes either. Other columns untouched, so `useSaveOperator` keeps working.
- `pfmi_complete_assessment(_assessment_id, _summary)`: permission test unchanged (`edit` or `workflow_action`); requires `in_progress`; sets `pending_approval`, `overall_rating` (proposed), `summary`, `submitted_by/at`; the last return reason stays on the row until approval and every return is kept in the event log. Event `PFMI_ASSESSMENT_SUBMITTED`; audit via `prudential_audit_event`. Returns `{ok, status, overall_rating}`.
- `pfmi_approve_assessment(_assessment_id)`: `can_act_on_payment_oversight(auth.uid(),'approve')`; row lock; `pending_approval` only; different-officer rule from Decisions (code `SAME_PERSON`), no Super Administrator exemption, consistent with Fix 9; recalculates overall rating; sets `completed`, `completed_by/at` and `approved_by/at`; updates the operator through the guarded path; opens follow-ups through private `pfmi_open_followups_internal` (not callable by signed-in users) which inserts into `prudential_actions` with `created_by = approver`, `source_type = 'pfmi_assessment'`, severity high for not observed and medium for partly observed, `evidence_required = true`, `due_date = returns_local_today() + 30` (not observed) or `+ 90` (partly observed), title "PFMI Principle N — <title>: <rating>", description from the narrative, and audits each as `prudential_action_issued`. It does not go through `prudential_action_issue`, because that checks the caller's institution scope. Linked institution = `operator.entity_id` present in `licensees`. Events `PFMI_ASSESSMENT_APPROVED`, `PFMI_FOLLOWUP_OPENED` / `PFMI_FOLLOWUP_NOT_OPENED`. Existing `prudential.pfmi_non_observance` notification moves here (queue only; no real email is sent in testing).
- `pfmi_return_assessment(_assessment_id, _reason)`: same permission and separation; reason ≥ 10 characters; back to `in_progress`; event `PFMI_ASSESSMENT_RETURNED`.
- `prudential_action_update`: restated in full with two added refusals when the patch changes `due_date` (reason of at least 10 characters; date not before `returns_local_today()`); saved first in `before-0112/`. Verified in Section 1 for a PFMI action and an ordinary action.
- `pfmi_start_assessment`: the "already open" test covers `pending_approval` too.
- `pfmi_save_principle`: unchanged; it already refuses anything not `in_progress`.
- `enterprise_supervisory_overview` is not changed; its "in progress" count will not include pending assessments (follow-up).
- Fix 7 rule applies to the opened actions as to any other: the approver, as issuer, cannot complete or waive them.

## Frontend

- `src/hooks/usePaymentSystems.ts`: `useCompletePfmiAssessment` toast "Submitted for approval"; new `useApprovePfmiAssessment`, `useReturnPfmiAssessment`; row type gains the new fields; error messages for `SAME_PERSON`, `not_pending_approval`, `return_reason_required`.
- `src/lib/prudentialAssessmentRules.ts`: `pfmiStatusLabel`, `isPfmiEditable(status)`; unit tests beside the existing ones.
- `src/pages/prudential/PfmiAssessmentWizard.tsx`: as in the overview. Dates via the project's `yyyy-mm-dd` formatter.
- No shared component changes.

## Evidence and files (under `.lovable/reviews/returns-prudential/`)

- `before-0112/`: current bodies of the three routines, the two write rules and the action origin check.
- `verify-fix11.sql`: Section 0 read-only (status values in use, in-progress assessments, operators without a linked institution, operators whose compliance level differs from their latest completed assessment, staff who can complete today but lack approve rights, staff holding `approve` without `manage_payment_oversight`); Section 1 in one rolled-back transaction (submit, self-approve refused, approve by another, return needs reason, follow-up per partly/not observed principle, unlinked operator records the note, direct writes refused, completed assessment refuses everything).
- `fix-11-fixtures.sql` and example data: principles list, one operator linked to a QA institution and one unlinked, one in-progress assessment each.
- Browser journeys with separate sign-ins: assessor rates and submits; same person sees no working approve; second officer returns with reason; assessor resubmits; second officer approves; actions appear on the institution. Read-only and negative checks by API only.
- `rollback-0112.sql`, review note `fix-11-pfmi-approval.md` with follow-ups, one `drizzle/AGENTS.md` rule, roadmap update.
- Typecheck and full unit run compared with the baseline of 9 failures in 3 files.
