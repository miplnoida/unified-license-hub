# Rollback of change 0071 (not applied)

The earlier definitions of every changed routine are in `pre-change-functions.dump.txt`.
Restoring them wholesale would reopen three confirmed bypasses (classification change,
repeat submission, form-response edits under review), so rollback is per symptom:

| Symptom | Safe rollback |
|---|---|
| Submission refused with REQUIRED_FORMS_INCOMPLETE for a legitimate case | Re-create `submit_application` from `0071_licensing_lifecycle.expanded.sql` without the block that starts "Same transaction: link requirements"; keep the ALREADY_SUBMITTED guard and the pin block. |
| RFI at a later step must not reopen the application | Remove the `OR (v_status = 'in_progress' AND v_submitted IS NOT NULL)` line in `trg_application_rfi_open_sets_info_requested`; keep `application_can_respond_rfi` so applicants can still answer. |
| Readiness panel problem | `DROP FUNCTION public.application_licensing_readiness_view(uuid);` and remove the panel from the page. |
| Form-response lock blocks a legitimate staff tool | `DROP TRIGGER trg_form_responses_application_lock ON public.form_responses;` only together with an equivalent access rule; never leave responses editable under review. |
| Payments rules | Do not restore. They granted nothing while signed-in accounts hold no write right on the table. |

Never restored: the status-only editability list in `application_classification_update`,
the missing submission-date check in `submit_application`, and the applicant branch of the
RFI response write rule.
