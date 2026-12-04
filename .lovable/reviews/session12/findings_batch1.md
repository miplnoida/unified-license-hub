# Batch 1 — static certification review

Scope: all 44 IDs in open_04.md, open_06.md and open_08.md. Read-only source review; no project edits, database mutations, email, edge invocations or test execution. No runtime certification is claimed. READY_FOR_QA means the traced path is available for QA, not that it has passed. Migration evidence includes Supabase baseline/history and later Drizzle patches (notably 0017, 0045, 0071, 0072, 0085). Deployment parity was not established.

## Evidence and limits
Earlier functional-tracker entries (including DEF-E3-70/71/82) were context, not proof of current defects. D6 reconfirms the effective-date issue. Missing finance access on a licensing-only role is not automatically a payments defect. Tests were read where useful, never executed. Exact data-dependent service names, workflow action captions and dynamic form field labels come from published owner configuration; the instructions below identify fixed controls and the required configuration, rather than inventing labels. This is not an exhaustive browser button-by-button certification; configurable and unexercised controls remain runtime QA work.

## T04-01-B — READY_FOR_QA

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Applicant with licensing can_submit. /applications/new → choose Sector, Sub-sector and Category → Next → complete applicable form → Save Draft. Start another /applications/new in a new navigation, save different values, reopen each draft from /applications.

**Journey and database rule:** NewApplication.tsx → create_application_draft / application_classification_update / application_draft_save. Drizzle 0085 replaces registration-based draft reuse with client_request_id retry identity and merges only the active application/form answers. Drizzle 0071 and 0072 pin/reconcile form requirements.

**Read back:** applications: id, application_number, applicant_id, status, data (client_request_id, forms_data, form_version_ids); application_form_requirements: application_id, template_id, form_version_id, is_required. Compare distinct ids and answers after reload.

**Negative QA:** Try missing required values, a second unrelated applicant, a role lacking the stated command permission and a terminal/wrong-state record. Expect server refusal, no status/ledger/canonical mutation, then retry with the authorized actor and valid state. Do not infer this from button hiding alone.

## T04-01-C — READY_FOR_QA

**Expected:** Correct published form and fee rules loaded Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Applicant with licensing can_submit. /applications/new → choose Sector, Sub-sector and Category → Next → complete applicable form → Save Draft. Start another /applications/new in a new navigation, save different values, reopen each draft from /applications.

**Journey and database rule:** NewApplication.tsx → create_application_draft / application_classification_update / application_draft_save. Drizzle 0085 replaces registration-based draft reuse with client_request_id retry identity and merges only the active application/form answers. Drizzle 0071 and 0072 pin/reconcile form requirements.

**Read back:** applications: id, application_number, applicant_id, status, data (client_request_id, forms_data, form_version_ids); application_form_requirements: application_id, template_id, form_version_id, is_required. Compare distinct ids and answers after reload.

## T04-02-B — DEFECT

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Applicant. /applications/:id/continue → finish required fields/uploads → Save → payment step → Simulate/complete payment → final submission confirmation.

**Journey and database rule:** NewApplication.handleFinalSubmit → verify-and-submit → can_submit_application → submit_application; Drizzle 0071 prevents duplicate submission while under review; 0072 supplies prerequisite requirement validation. See D1 for zero/waiver failure.

**Read back:** applications.status, submitted_at, data; application_form_requirements; workflow_instances.entity_id,current_step_id,status; payments.application_id,status; audit_logs.

**Confirmed failure:** D1: Initial submission requires a payment row even when nothing is payable (full file:line, root cause and smallest fix below).

## T04-03-B — READY_FOR_QA

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Officer with application_management workflow authority opens /applications/:id → RFI tab → Raise RFI → enter prompt and due date → Send. Owner responds through the same application RFI tab; officer closes request. Applicant continues correction form and resubmits.

**Journey and database rule:** RaiseRfiDialog / ApplicationRfiTab → application_rfi_raise / application_rfi_submit_response / application_rfi_close; Drizzle 0071 restricts response ownership, refuses closed responses and restores review state only after the remaining open RFIs close. Draft editing/resubmission uses the governed draft-save and submission commands.

**Read back:** application_rfis: application_id,status,raised_by,closed_by,closed_at; application_rfi_items; application_rfi_responses; applications.status,submitted_at; approval_actions; audit_logs.

**Negative QA:** Try missing required values, a second unrelated applicant, a role lacking the stated command permission and a terminal/wrong-state record. Expect server refusal, no status/ledger/canonical mutation, then retry with the authorized actor and valid state. Do not infer this from button hiding alone.

## T04-04-C — READY_FOR_QA

**Expected:** Mandatory gates prevent premature recommendation Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Assigned officer, then independently authorized workflow reviewer. /applications/:id → Sufficiency / Licensing readiness → complete mandatory items → Workflow → configured recommendation action, enter rationale → confirm.

**Journey and database rule:** SufficiencyPanel / LicensingReadinessPanel / WorkflowPanel → evaluate-application-sufficiency, application_licensing_readiness_view and governed workflow command. perform_final_workflow_approval rechecks readiness; Drizzle 0071 reconciles filed responses before evaluating readiness. User_can_act_on_workflow_step supplies button eligibility.

**Read back:** application_sufficiency_evaluations; workflow_instances; approval_step_actions; approval_actions; application_form_requirements; audit_logs. Read each application_id link and refusal without decision-state change.

## T04-05-A — READY_FOR_QA

**Expected:** Licence and conditions visible in registry and portal

**Role / route / QA actions:** Independent reviewer and final authority configured for the current workflow step. /applications/:id → Workflow → return/recommend as configured → authority Approve; /licenses/:id → certificate/conditions; applicant reopens application/licence from dashboard.

**Journey and database rule:** WorkflowPanel → configured workflow edge command → perform_final_workflow_approval → readiness + provisioning / certificate path. LicenseConditionsPanel uses license_condition_create/set_status/delete; issuance and conditions are separate actions, not automatic evidence that any conditions were attached.

**Read back:** applications.status; licenses.id,application_id,status,license_number; license_conditions. Verify certificate linkage and entity licence visibility; inspect approval_actions and audit_logs.

## T04-06-A — READY_FOR_QA

**Expected:** No licence created; appeal eligibility recorded

**Role / route / QA actions:** Applicant withdraws own nonterminal filing: /applications/:id → Withdraw → Reason → confirm. Separately, authorized workflow decision authority chooses Reject with reason on a submitted application; inspect the decision/appeal entry, not an issued licence.

**Journey and database rule:** applicationWithdraw → withdraw_application (20260828144746…:298) checks actor/state/reason, cancels workflow and notifies. Workflow rejection uses the governed decision command, not application_record_action (which explicitly refuses final actions).

**Read back:** applications.status,rejected_at; workflow_instances.status; approval_actions.action,comments; licence decision/appeal records and audit_logs. Confirm no new licenses row for rejected/withdrawn application.

## T04-06-B — READY_FOR_QA

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Applicant withdraws own nonterminal filing: /applications/:id → Withdraw → Reason → confirm. Separately, authorized workflow decision authority chooses Reject with reason on a submitted application; inspect the decision/appeal entry, not an issued licence.

**Journey and database rule:** applicationWithdraw → withdraw_application (20260828144746…:298) checks actor/state/reason, cancels workflow and notifies. Workflow rejection uses the governed decision command, not application_record_action (which explicitly refuses final actions).

**Read back:** applications.status,rejected_at; workflow_instances.status; approval_actions.action,comments; licence decision/appeal records and audit_logs. Confirm no new licenses row for rejected/withdrawn application.

**Negative QA:** Try missing required values, a second unrelated applicant, a role lacking the stated command permission and a terminal/wrong-state record. Expect server refusal, no status/ledger/canonical mutation, then retry with the authorized actor and valid state. Do not infer this from button hiding alone.

## T04-06-C — READY_FOR_QA

**Expected:** No licence created; appeal eligibility recorded Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Applicant withdraws own nonterminal filing: /applications/:id → Withdraw → Reason → confirm. Separately, authorized workflow decision authority chooses Reject with reason on a submitted application; inspect the decision/appeal entry, not an issued licence.

**Journey and database rule:** applicationWithdraw → withdraw_application (20260828144746…:298) checks actor/state/reason, cancels workflow and notifies. Workflow rejection uses the governed decision command, not application_record_action (which explicitly refuses final actions).

**Read back:** applications.status,rejected_at; workflow_instances.status; approval_actions.action,comments; licence decision/appeal records and audit_logs. Confirm no new licenses row for rejected/withdrawn application.

## T04-07-A — DEFECT

**Expected:** Advisory output, evidence and server audit retained

**Role / route / QA actions:** Application officer / analyst. /applications/:id → AI Assessment → Generate assessment → inspect evidence/routing → Analyst accepted or Override with reason.

**Journey and database rule:** ApplicationAiAssessmentPanel → generate-application-ai-assessment → application_ai_assessments; analyst decision currently uses direct UPDATE. Generation has a server audit insert; that does not cure routing-decision attribution in D7.

**Read back:** application_ai_assessments.application_id,status,routing_decision,routing_decision_by,routing_decision_at,routing_decision_reason,raw_response; audit_logs; notification records.

**Confirmed failure:** D7: AI analyst routing decision is writable with client-declared actor and time (full file:line, root cause and smallest fix below).

## T04-07-B — DEFECT

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Application officer / analyst. /applications/:id → AI Assessment → Generate assessment → inspect evidence/routing → Analyst accepted or Override with reason.

**Journey and database rule:** ApplicationAiAssessmentPanel → generate-application-ai-assessment → application_ai_assessments; analyst decision currently uses direct UPDATE. Generation has a server audit insert; that does not cure routing-decision attribution in D7.

**Read back:** application_ai_assessments.application_id,status,routing_decision,routing_decision_by,routing_decision_at,routing_decision_reason,raw_response; audit_logs; notification records.

**Confirmed failure:** D7: AI analyst routing decision is writable with client-declared actor and time (full file:line, root cause and smallest fix below).

## T04-07-C — DEFECT

**Expected:** Advisory output, evidence and server audit retained Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Application officer / analyst. /applications/:id → AI Assessment → Generate assessment → inspect evidence/routing → Analyst accepted or Override with reason.

**Journey and database rule:** ApplicationAiAssessmentPanel → generate-application-ai-assessment → application_ai_assessments; analyst decision currently uses direct UPDATE. Generation has a server audit insert; that does not cure routing-decision attribution in D7.

**Read back:** application_ai_assessments.application_id,status,routing_decision,routing_decision_by,routing_decision_at,routing_decision_reason,raw_response; audit_logs; notification records.

**Confirmed failure:** D7: AI analyst routing decision is writable with client-declared actor and time (full file:line, root cause and smallest fix below).

## T06-01-A — READY_FOR_QA

**Expected:** Fee, verification and expiry updated with history

**Role / route / QA actions:** Primary user with can_submit and an entitled licence: /post-license/new → select licence and renewal service → complete required forms/pay assessed fees → Submit. Officer alternative: /licenses/:id → Start renewal; independent license_management.approve checker → Approve renewal.

**Journey and database rule:** NewPostLicenseApplication → governed draft/submit → post_license_effect_plan / apply_post_license_effect. Internal LicenseCurrentStepPanel → useLicenseLifecycleAction → license_lifecycle_step → license_lifecycle_action. Fee/verification gate precedes APPROVE_RENEWAL; term history is written by the command.

**Read back:** applications.data/license link; licenses.valid_until,status; license_renewals; license_terms; license_fee_assessments.status,blocking; license_verification_cases.status; audit_logs.

## T06-01-B — READY_FOR_QA

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Primary user with can_submit and an entitled licence: /post-license/new → select licence and renewal service → complete required forms/pay assessed fees → Submit. Officer alternative: /licenses/:id → Start renewal; independent license_management.approve checker → Approve renewal.

**Journey and database rule:** NewPostLicenseApplication → governed draft/submit → post_license_effect_plan / apply_post_license_effect. Internal LicenseCurrentStepPanel → useLicenseLifecycleAction → license_lifecycle_step → license_lifecycle_action. Fee/verification gate precedes APPROVE_RENEWAL; term history is written by the command.

**Read back:** applications.data/license link; licenses.valid_until,status; license_renewals; license_terms; license_fee_assessments.status,blocking; license_verification_cases.status; audit_logs.

**Negative QA:** Try missing required values, a second unrelated applicant, a role lacking the stated command permission and a terminal/wrong-state record. Expect server refusal, no status/ledger/canonical mutation, then retry with the authorized actor and valid state. Do not infer this from button hiding alone.

## T06-03-A — READY_FOR_QA

**Expected:** Approved changes sync canonical registry

**Role / route / QA actions:** Primary user with entitled licence and configured ownership/key-person service. /post-license/new → choose licence/service → select canonical individual, enter proposed change and required F&P subject → complete forms → Submit. Authorized reviewer approves via application workflow.

**Journey and database rule:** NewPostLicenseApplication / PostLicenseApplicationForms → create_application_draft → submit_application → ensure_post_license_fp_links → final workflow approval → assert_post_license_fp_effect_alignment / apply_post_license_effect. Server resolves service/licence context instead of trusting submitted entity ids.

**Read back:** applications.entity_id,data,request_kind; post-licence effect records; canonical individual/entity relationships and related F&P links. Compare the effect plan target ids with applied canonical rows and audit_logs, rather than only the JSON form answers.

**Additional control defect:** D3 affects the alternate staff variation-matter approval route; the filing route above is separate.

## T06-03-B — READY_FOR_QA

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Primary user with entitled licence and configured ownership/key-person service. /post-license/new → choose licence/service → select canonical individual, enter proposed change and required F&P subject → complete forms → Submit. Authorized reviewer approves via application workflow.

**Journey and database rule:** NewPostLicenseApplication / PostLicenseApplicationForms → create_application_draft → submit_application → ensure_post_license_fp_links → final workflow approval → assert_post_license_fp_effect_alignment / apply_post_license_effect. Server resolves service/licence context instead of trusting submitted entity ids.

**Read back:** applications.entity_id,data,request_kind; post-licence effect records; canonical individual/entity relationships and related F&P links. Compare the effect plan target ids with applied canonical rows and audit_logs, rather than only the JSON form answers.

**Additional control defect:** D3 affects the alternate staff variation-matter approval route; the filing route above is separate.

**Negative QA:** Try missing required values, a second unrelated applicant, a role lacking the stated command permission and a terminal/wrong-state record. Expect server refusal, no status/ledger/canonical mutation, then retry with the authorized actor and valid state. Do not infer this from button hiding alone.

## T06-03-C — READY_FOR_QA

**Expected:** Approved changes sync canonical registry Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Primary user with entitled licence and configured ownership/key-person service. /post-license/new → choose licence/service → select canonical individual, enter proposed change and required F&P subject → complete forms → Submit. Authorized reviewer approves via application workflow.

**Journey and database rule:** NewPostLicenseApplication / PostLicenseApplicationForms → create_application_draft → submit_application → ensure_post_license_fp_links → final workflow approval → assert_post_license_fp_effect_alignment / apply_post_license_effect. Server resolves service/licence context instead of trusting submitted entity ids.

**Read back:** applications.entity_id,data,request_kind; post-licence effect records; canonical individual/entity relationships and related F&P links. Compare the effect plan target ids with applied canonical rows and audit_logs, rather than only the JSON form answers.

**Additional control defect:** D3 affects the alternate staff variation-matter approval route; the filing route above is separate.

## T06-04-A — READY_FOR_QA

**Expected:** Approval updates relevant register and obligations

**Role / route / QA actions:** Primary user with entitled licence and configured establishment/business-change service. /post-license/new → select licence/service → establishment target/new details → forms → Submit; independent configured application reviewer approves.

**Journey and database rule:** Post-licence wizard → set_application_establishment_target / post_license_establishment_input → submit_application → post_license_effect_plan → apply_post_license_effect in final workflow approval. The separate staff variation-matter approval button has D3; do not confuse it with the filing workflow.

**Read back:** applications.data,entity_id,request_kind; canonical establishment target and post-licence effect rows; obligations created by approved effect; audit_logs. Read plan/applied ids and canonical address/business values after reload.

**Additional control defect:** D3 affects the alternate staff variation-matter approval route; the filing route above is separate.

## T06-04-B — READY_FOR_QA

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Primary user with entitled licence and configured establishment/business-change service. /post-license/new → select licence/service → establishment target/new details → forms → Submit; independent configured application reviewer approves.

**Journey and database rule:** Post-licence wizard → set_application_establishment_target / post_license_establishment_input → submit_application → post_license_effect_plan → apply_post_license_effect in final workflow approval. The separate staff variation-matter approval button has D3; do not confuse it with the filing workflow.

**Read back:** applications.data,entity_id,request_kind; canonical establishment target and post-licence effect rows; obligations created by approved effect; audit_logs. Read plan/applied ids and canonical address/business values after reload.

**Additional control defect:** D3 affects the alternate staff variation-matter approval route; the filing route above is separate.

**Negative QA:** Try missing required values, a second unrelated applicant, a role lacking the stated command permission and a terminal/wrong-state record. Expect server refusal, no status/ledger/canonical mutation, then retry with the authorized actor and valid state. Do not infer this from button hiding alone.

## T06-04-C — READY_FOR_QA

**Expected:** Approval updates relevant register and obligations Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Primary user with entitled licence and configured establishment/business-change service. /post-license/new → select licence/service → establishment target/new details → forms → Submit; independent configured application reviewer approves.

**Journey and database rule:** Post-licence wizard → set_application_establishment_target / post_license_establishment_input → submit_application → post_license_effect_plan → apply_post_license_effect in final workflow approval. The separate staff variation-matter approval button has D3; do not confuse it with the filing workflow.

**Read back:** applications.data,entity_id,request_kind; canonical establishment target and post-licence effect rows; obligations created by approved effect; audit_logs. Read plan/applied ids and canonical address/business values after reload.

**Additional control defect:** D3 affects the alternate staff variation-matter approval route; the filing route above is separate.

## T06-05-A — READY_FOR_QA

**Expected:** Blocked until conditions met; final status correct

**Role / route / QA actions:** Officer with license_management.manage_license_actions: /licenses/:id → open surrender matter → complete review / prerequisites → Accept surrender, reason and required fields. First leave a blocking fee or incomplete verification; then resolve it with the authorized finance/verifier role and retry.

**Journey and database rule:** LicenseCurrentStepPanel → useLicenseLifecycleAction → license_lifecycle_step ACCEPT_SURRENDER → license_lifecycle_gates → license_lifecycle_action. ACCEPT_SURRENDER is correctly named in the guard; adverse due-process blockers cannot be overridden.

**Read back:** licenses.status; license_lifecycle_matters.stage,status; license_decisions.decision,effective_date,rationale; license_fee_assessments.status,blocking; license_verification_cases.status; audit_logs.

## T06-05-B — READY_FOR_QA

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Officer with license_management.manage_license_actions: /licenses/:id → open surrender matter → complete review / prerequisites → Accept surrender, reason and required fields. First leave a blocking fee or incomplete verification; then resolve it with the authorized finance/verifier role and retry.

**Journey and database rule:** LicenseCurrentStepPanel → useLicenseLifecycleAction → license_lifecycle_step ACCEPT_SURRENDER → license_lifecycle_gates → license_lifecycle_action. ACCEPT_SURRENDER is correctly named in the guard; adverse due-process blockers cannot be overridden.

**Read back:** licenses.status; license_lifecycle_matters.stage,status; license_decisions.decision,effective_date,rationale; license_fee_assessments.status,blocking; license_verification_cases.status; audit_logs.

**Negative QA:** Try missing required values, a second unrelated applicant, a role lacking the stated command permission and a terminal/wrong-state record. Expect server refusal, no status/ledger/canonical mutation, then retry with the authorized actor and valid state. Do not infer this from button hiding alone.

## T06-05-C — READY_FOR_QA

**Expected:** Blocked until conditions met; final status correct Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Officer with license_management.manage_license_actions: /licenses/:id → open surrender matter → complete review / prerequisites → Accept surrender, reason and required fields. First leave a blocking fee or incomplete verification; then resolve it with the authorized finance/verifier role and retry.

**Journey and database rule:** LicenseCurrentStepPanel → useLicenseLifecycleAction → license_lifecycle_step ACCEPT_SURRENDER → license_lifecycle_gates → license_lifecycle_action. ACCEPT_SURRENDER is correctly named in the guard; adverse due-process blockers cannot be overridden.

**Read back:** licenses.status; license_lifecycle_matters.stage,status; license_decisions.decision,effective_date,rationale; license_fee_assessments.status,blocking; license_verification_cases.status; audit_logs.

## T06-06-A — DEFECT

**Expected:** Lifecycle history and public status correct

**Role / route / QA actions:** Officer with manage_license_actions: /licenses/:id → Begin suspension → Issue notice → Record representation → Close representation period → Conclude evidence review → Suspend licence; then Begin reinstatement → Complete reinstatement verification → Reinstate.

**Journey and database rule:** Server-provided action model → LicenseCurrentStepPanel → license_lifecycle_step → license_lifecycle_action. Notice/evidence stages are checked, but D2 bypasses fee/verification gates and D6 applies future-dated status immediately.

**Read back:** licenses.status; license_lifecycle_matters.stage; license_matter_notices; license_matter_representations; license_decisions.effective_date,maker_id,checker_id; audit_logs.

**Confirmed failure:** D2: Lifecycle financial/verification guard uses nonexistent decision keys (full file:line, root cause and smallest fix below); D6: Licence status changes immediately despite a future effective date (full file:line, root cause and smallest fix below).

## T06-06-B — DEFECT

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Officer with manage_license_actions: /licenses/:id → Begin suspension → Issue notice → Record representation → Close representation period → Conclude evidence review → Suspend licence; then Begin reinstatement → Complete reinstatement verification → Reinstate.

**Journey and database rule:** Server-provided action model → LicenseCurrentStepPanel → license_lifecycle_step → license_lifecycle_action. Notice/evidence stages are checked, but D2 bypasses fee/verification gates and D6 applies future-dated status immediately.

**Read back:** licenses.status; license_lifecycle_matters.stage; license_matter_notices; license_matter_representations; license_decisions.effective_date,maker_id,checker_id; audit_logs.

**Confirmed failure:** D2: Lifecycle financial/verification guard uses nonexistent decision keys (full file:line, root cause and smallest fix below).

## T06-07-A — DEFECT

**Expected:** Effective date and obligations follow policy

**Role / route / QA actions:** Owner-operated scheduled worker for expiry; authorized lifecycle officer for revocation. Open /licenses/:id → expiry/adverse matter; for revocation issue notice, receive representations, conclude evidence review and Revoke licence.

**Journey and database rule:** license-expiry-sweep edge requires worker invocation and calls service-only license_expiry_sweep_run; interactive revocation uses license_lifecycle_step / action. D2 and D6 affect revocation. Do not invoke the sweep in this read-only audit.

**Read back:** license_expiry_sweep_runs; licenses.status,valid_until; license_lifecycle_matters; license_decisions.effective_date; audit_logs; resulting obligations.

**Confirmed failure:** D2: Lifecycle financial/verification guard uses nonexistent decision keys (full file:line, root cause and smallest fix below); D6: Licence status changes immediately despite a future effective date (full file:line, root cause and smallest fix below).

## T06-07-B — DEFECT

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Owner-operated scheduled worker for expiry; authorized lifecycle officer for revocation. Open /licenses/:id → expiry/adverse matter; for revocation issue notice, receive representations, conclude evidence review and Revoke licence.

**Journey and database rule:** license-expiry-sweep edge requires worker invocation and calls service-only license_expiry_sweep_run; interactive revocation uses license_lifecycle_step / action. D2 and D6 affect revocation. Do not invoke the sweep in this read-only audit.

**Read back:** license_expiry_sweep_runs; licenses.status,valid_until; license_lifecycle_matters; license_decisions.effective_date; audit_logs; resulting obligations.

**Confirmed failure:** D2: Lifecycle financial/verification guard uses nonexistent decision keys (full file:line, root cause and smallest fix below).

## T06-07-C — DEFECT

**Expected:** Effective date and obligations follow policy Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Owner-operated scheduled worker for expiry; authorized lifecycle officer for revocation. Open /licenses/:id → expiry/adverse matter; for revocation issue notice, receive representations, conclude evidence review and Revoke licence.

**Journey and database rule:** license-expiry-sweep edge requires worker invocation and calls service-only license_expiry_sweep_run; interactive revocation uses license_lifecycle_step / action. D2 and D6 affect revocation. Do not invoke the sweep in this read-only audit.

**Read back:** license_expiry_sweep_runs; licenses.status,valid_until; license_lifecycle_matters; license_decisions.effective_date; audit_logs; resulting obligations.

**Confirmed failure:** D2: Lifecycle financial/verification guard uses nonexistent decision keys (full file:line, root cause and smallest fix below); D6: Licence status changes immediately despite a future effective date (full file:line, root cause and smallest fix below).

## T06-08-C — BLOCKED

**Expected:** Decision linked, notification and audit persisted Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Appeal officer / panel-authorized decision maker. /admin/license-appeals → open appeal → progress available hearing/determination action with reason; applicant reads /appeals.

**Journey and database rule:** useLicenseAppeals governed RPC adapter → appeal state/authority commands; LicenseDecisionAppealsPanel reads linked licence decisions. Determination, notification delivery and panel membership must be verified with owner-provided authorized panel fixtures.

**Read back:** license_decision_appeals.status,decision_id; license_decisions; appeal panel membership and audit_logs; notification outbox/delivery records. Do not use absence of email as proof of code failure.

**Owner prerequisite:** Owner must provide a panel-authorized appeal determination account, active panel membership and a linked appeal ready for determination; the previous round only lodged/acknowledged it.

## T08-01-A — READY_FOR_QA

**Expected:** Amount, currency and effective version correct

**Role / route / QA actions:** Applicant chooses classification/service in /applications/new or /post-license/new, completes forms, then opens fee/payment step. Finance configuration editor supplies effective published schedules for new, renewal and variation.

**Journey and database rule:** assessmentClient.ensureFeeAssessment / fetchFeeAssessmentState → fee_assessment_ensure → fee_assessment_resolve_lines (Drizzle 0017 consumes fee rules) → immutable assessment/lines and append-only ledger. Browser-supplied payment amount is not authoritative.

**Read back:** fee_assessments.application_id,currency,assessed_total,config_snapshot,status; fee_assessment_lines; fee_configurations effective dates/version; fee_ledger_entries. Verify configured schedule boundary dates with a fixture, not wall-clock guesswork.

## T08-01-B — READY_FOR_QA

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Applicant chooses classification/service in /applications/new or /post-license/new, completes forms, then opens fee/payment step. Finance configuration editor supplies effective published schedules for new, renewal and variation.

**Journey and database rule:** assessmentClient.ensureFeeAssessment / fetchFeeAssessmentState → fee_assessment_ensure → fee_assessment_resolve_lines (Drizzle 0017 consumes fee rules) → immutable assessment/lines and append-only ledger. Browser-supplied payment amount is not authoritative.

**Read back:** fee_assessments.application_id,currency,assessed_total,config_snapshot,status; fee_assessment_lines; fee_configurations effective dates/version; fee_ledger_entries. Verify configured schedule boundary dates with a fixture, not wall-clock guesswork.

**Negative QA:** Try missing required values, a second unrelated applicant, a role lacking the stated command permission and a terminal/wrong-state record. Expect server refusal, no status/ledger/canonical mutation, then retry with the authorized actor and valid state. Do not infer this from button hiding alone.

## T08-01-C — READY_FOR_QA

**Expected:** Amount, currency and effective version correct Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Applicant chooses classification/service in /applications/new or /post-license/new, completes forms, then opens fee/payment step. Finance configuration editor supplies effective published schedules for new, renewal and variation.

**Journey and database rule:** assessmentClient.ensureFeeAssessment / fetchFeeAssessmentState → fee_assessment_ensure → fee_assessment_resolve_lines (Drizzle 0017 consumes fee rules) → immutable assessment/lines and append-only ledger. Browser-supplied payment amount is not authoritative.

**Read back:** fee_assessments.application_id,currency,assessed_total,config_snapshot,status; fee_assessment_lines; fee_configurations effective dates/version; fee_ledger_entries. Verify configured schedule boundary dates with a fixture, not wall-clock guesswork.

## T08-02-A — READY_FOR_QA

**Expected:** Idempotent payment linked to invoice and case

**Role / route / QA actions:** Applicant: /applications/:id/continue → payment step → Simulate payment once → repeat/reload → invoice download. Finance with fee_management.edit: /payments/:id → Issue receipt if missing. Never use a licensing officer lacking finance authority as the finance fixture.

**Journey and database rule:** handleProcessPayment → create_or_get_application_payment → complete_or_get_application_payment; application lock and settled-outstanding reuse prevent repeated credit; settlement trigger allocates ledger entries. payment_receipt_issue uses Drizzle 0045 owner-or-finance authority and assessment-backed receipt. Invoice helper renders invoice/receipt evidence.

**Read back:** payments.id,application_id,amount,currency,status,transaction_ref,receipt_number; fee_payment_allocations; fee_ledger_entries; payment_receipts.payment_id,receipt_number,total_amount,currency; invoice record/link; audit_logs. Same payment/allocation on retry.

## T08-02-B — READY_FOR_QA

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Applicant: /applications/:id/continue → payment step → Simulate payment once → repeat/reload → invoice download. Finance with fee_management.edit: /payments/:id → Issue receipt if missing. Never use a licensing officer lacking finance authority as the finance fixture.

**Journey and database rule:** handleProcessPayment → create_or_get_application_payment → complete_or_get_application_payment; application lock and settled-outstanding reuse prevent repeated credit; settlement trigger allocates ledger entries. payment_receipt_issue uses Drizzle 0045 owner-or-finance authority and assessment-backed receipt. Invoice helper renders invoice/receipt evidence.

**Read back:** payments.id,application_id,amount,currency,status,transaction_ref,receipt_number; fee_payment_allocations; fee_ledger_entries; payment_receipts.payment_id,receipt_number,total_amount,currency; invoice record/link; audit_logs. Same payment/allocation on retry.

**Negative QA:** Try missing required values, a second unrelated applicant, a role lacking the stated command permission and a terminal/wrong-state record. Expect server refusal, no status/ledger/canonical mutation, then retry with the authorized actor and valid state. Do not infer this from button hiding alone.

## T08-02-C — READY_FOR_QA

**Expected:** Idempotent payment linked to invoice and case Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Applicant: /applications/:id/continue → payment step → Simulate payment once → repeat/reload → invoice download. Finance with fee_management.edit: /payments/:id → Issue receipt if missing. Never use a licensing officer lacking finance authority as the finance fixture.

**Journey and database rule:** handleProcessPayment → create_or_get_application_payment → complete_or_get_application_payment; application lock and settled-outstanding reuse prevent repeated credit; settlement trigger allocates ledger entries. payment_receipt_issue uses Drizzle 0045 owner-or-finance authority and assessment-backed receipt. Invoice helper renders invoice/receipt evidence.

**Read back:** payments.id,application_id,amount,currency,status,transaction_ref,receipt_number; fee_payment_allocations; fee_ledger_entries; payment_receipts.payment_id,receipt_number,total_amount,currency; invoice record/link; audit_logs. Same payment/allocation on retry.

## T08-03-A — DEFECT

**Expected:** No duplicate credit; unmatched items flagged

**Role / route / QA actions:** Finance fee_management.edit: /admin/fees → Operations / reconciliation → source, statement reference, JSON items → ingest → review unmatched/exception items → resolve.

**Journey and database rule:** FeeOperationsPanel → ingestReconciliation / resolveReconciliationItem → fee_reconciliation_ingest / fee_reconciliation_resolve. Ingest matches transaction reference/amount/currency and records exceptions without issuing a second payment credit. See D4 for optional-currency corruption.

**Read back:** fee_reconciliation_runs; fee_reconciliation_items.external_reference,external_amount,external_currency,status,exception_code,payment_id,resolution,resolved_by; payments; fee_ledger_entries; audit_logs.

**Confirmed failure:** D4: Reconciliation can persist the wrong currency while marking a match (full file:line, root cause and smallest fix below).

## T08-03-B — DEFECT

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Finance fee_management.edit: /admin/fees → Operations / reconciliation → source, statement reference, JSON items → ingest → review unmatched/exception items → resolve.

**Journey and database rule:** FeeOperationsPanel → ingestReconciliation / resolveReconciliationItem → fee_reconciliation_ingest / fee_reconciliation_resolve. Ingest matches transaction reference/amount/currency and records exceptions without issuing a second payment credit. See D4 for optional-currency corruption.

**Read back:** fee_reconciliation_runs; fee_reconciliation_items.external_reference,external_amount,external_currency,status,exception_code,payment_id,resolution,resolved_by; payments; fee_ledger_entries; audit_logs.

**Confirmed failure:** D4: Reconciliation can persist the wrong currency while marking a match (full file:line, root cause and smallest fix below).

## T08-03-C — DEFECT

**Expected:** No duplicate credit; unmatched items flagged Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Finance fee_management.edit: /admin/fees → Operations / reconciliation → source, statement reference, JSON items → ingest → review unmatched/exception items → resolve.

**Journey and database rule:** FeeOperationsPanel → ingestReconciliation / resolveReconciliationItem → fee_reconciliation_ingest / fee_reconciliation_resolve. Ingest matches transaction reference/amount/currency and records exceptions without issuing a second payment credit. See D4 for optional-currency corruption.

**Read back:** fee_reconciliation_runs; fee_reconciliation_items.external_reference,external_amount,external_currency,status,exception_code,payment_id,resolution,resolved_by; payments; fee_ledger_entries; audit_logs.

**Confirmed failure:** D4: Reconciliation can persist the wrong currency while marking a match (full file:line, root cause and smallest fix below).

## T08-04-A — DEFECT

**Expected:** Ledger and gate update correctly

**Role / route / QA actions:** Applicant requests waiver/refund via application finance panel with amount/reason; distinct finance checker opens /admin/fees Operations and approves/rejects. Finance executes approved refund. Attempt same requester/checker and invalid amount first.

**Journey and database rule:** assessmentClient → fee_waiver_request / fee_waiver_decide / fee_refund_request / payment_refund_decide / fee_refund_execute. Server locks records, checks finance authority/rationale and waiver maker-checker; UI rationale is defective (D5), and initial fully waived submission has D1.

**Read back:** fee_waivers.status,requested_by,decided_by,decision_reason,approved_amount; payment_refunds; fee_ledger_entries.entry_type,amount,currency; fee_assessments.status; applications.status; audit_logs.

**Confirmed failure:** D1: Initial submission requires a payment row even when nothing is payable (full file:line, root cause and smallest fix below); D5: Waiver/refund decisions manufacture the checker rationale (full file:line, root cause and smallest fix below).

## T08-04-B — DEFECT

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Applicant requests waiver/refund via application finance panel with amount/reason; distinct finance checker opens /admin/fees Operations and approves/rejects. Finance executes approved refund. Attempt same requester/checker and invalid amount first.

**Journey and database rule:** assessmentClient → fee_waiver_request / fee_waiver_decide / fee_refund_request / payment_refund_decide / fee_refund_execute. Server locks records, checks finance authority/rationale and waiver maker-checker; UI rationale is defective (D5), and initial fully waived submission has D1.

**Read back:** fee_waivers.status,requested_by,decided_by,decision_reason,approved_amount; payment_refunds; fee_ledger_entries.entry_type,amount,currency; fee_assessments.status; applications.status; audit_logs.

**Confirmed failure:** D1: Initial submission requires a payment row even when nothing is payable (full file:line, root cause and smallest fix below); D5: Waiver/refund decisions manufacture the checker rationale (full file:line, root cause and smallest fix below).

## T08-04-C — DEFECT

**Expected:** Ledger and gate update correctly Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Applicant requests waiver/refund via application finance panel with amount/reason; distinct finance checker opens /admin/fees Operations and approves/rejects. Finance executes approved refund. Attempt same requester/checker and invalid amount first.

**Journey and database rule:** assessmentClient → fee_waiver_request / fee_waiver_decide / fee_refund_request / payment_refund_decide / fee_refund_execute. Server locks records, checks finance authority/rationale and waiver maker-checker; UI rationale is defective (D5), and initial fully waived submission has D1.

**Read back:** fee_waivers.status,requested_by,decided_by,decision_reason,approved_amount; payment_refunds; fee_ledger_entries.entry_type,amount,currency; fee_assessments.status; applications.status; audit_logs.

**Confirmed failure:** D1: Initial submission requires a payment row even when nothing is payable (full file:line, root cause and smallest fix below); D5: Waiver/refund decisions manufacture the checker rationale (full file:line, root cause and smallest fix below).

## T08-05-A — BLOCKED

**Expected:** Entity balance and base reporting accurate

**Role / route / QA actions:** Finance/reporting owner must supply the approved aging buckets, due-date basis, base currency, FX rate source/effective date and rounding policy, plus a non-base-currency overdue fixture.

**Journey and database rule:** Fee operations expose assessment/ledger currency, but that alone does not establish an approved arrears/base-reporting contract. No claim is made that formatting a currency is conversion or aging.

**Read back:** fee_assessments; fee_ledger_entries; monetary configuration and the owner-designated reporting/rate tables. Read expected original/base amounts against the approved policy once supplied.

**Owner prerequisite:** Owner must provide the approved arrears aging / FX reporting specification and rate-backed overdue non-base-currency fixture (due-date basis, buckets, rate date/source, rounding and expected base total).

## T08-05-B — BLOCKED

**Expected:** Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.

**Role / route / QA actions:** Finance/reporting owner must supply the approved aging buckets, due-date basis, base currency, FX rate source/effective date and rounding policy, plus a non-base-currency overdue fixture.

**Journey and database rule:** Fee operations expose assessment/ledger currency, but that alone does not establish an approved arrears/base-reporting contract. No claim is made that formatting a currency is conversion or aging.

**Read back:** fee_assessments; fee_ledger_entries; monetary configuration and the owner-designated reporting/rate tables. Read expected original/base amounts against the approved policy once supplied.

**Owner prerequisite:** Owner must provide the approved arrears aging / FX reporting specification and rate-backed overdue non-base-currency fixture (due-date basis, buckets, rate date/source, rounding and expected base total).

## T08-05-C — BLOCKED

**Expected:** Entity balance and base reporting accurate Persisted record, scope, audit and related data reconcile; no manual DB intervention.

**Role / route / QA actions:** Finance/reporting owner must supply the approved aging buckets, due-date basis, base currency, FX rate source/effective date and rounding policy, plus a non-base-currency overdue fixture.

**Journey and database rule:** Fee operations expose assessment/ledger currency, but that alone does not establish an approved arrears/base-reporting contract. No claim is made that formatting a currency is conversion or aging.

**Read back:** fee_assessments; fee_ledger_entries; monetary configuration and the owner-designated reporting/rate tables. Read expected original/base amounts against the approved policy once supplied.

**Owner prerequisite:** Owner must provide the approved arrears aging / FX reporting specification and rate-backed overdue non-base-currency fixture (due-date basis, buckets, rate date/source, rounding and expected base total).

## Defects to fix

Ordered by distinct open cases directly affected; counts overlap and do not mean the fix alone certifies each case. D3 is an additional confirmed requested-screen permission mismatch.

### D2 — Lifecycle financial/verification guard uses nonexistent decision keys (5 cases)
**Cases:** T06-06-A, T06-06-B, T06-07-A, T06-07-B, T06-07-C
**Location:** `supabase/migrations/20260821160649_cc2da903-e03e-4e75-b86a-0476463b36be.sql:317`
**Root cause:** license_lifecycle_step guards DECIDE_SUSPENSION, DECIDE_REVOCATION and DECIDE_REINSTATEMENT. The available-action model and underlying command actually use SUSPEND, REVOKE and REINSTATE (20260821152804_345ec186-8201-43f3-973d-36a89725ddc1.sql:124,517-525). Those actions therefore skip license_lifecycle_gates. Due-process preconditions are separate from that financial/verification gate.
**Smallest safe fix (proposal only):** Replace the three DECIDE_* literals in license_lifecycle_step with SUSPEND, REVOKE, REINSTATE. Also enforce the same gate inside license_lifecycle_action before mutation, since that routine is callable directly; retain its existing authority and due-process checks.

### D1 — Initial submission requires a payment row even when nothing is payable (4 cases)
**Cases:** T04-02-B, T08-04-A, T08-04-B, T08-04-C
**Location:** `supabase/migrations/20260829130701_cc55e4a9-d168-4371-91a2-f4689ac18100.sql:820`
**Root cause:** submit_application counts completed payment rows and refuses initial filings with none. complete_or_get_application_payment returns not_required for zero outstanding (20260829152128_065d4ced-4853-403a-b36d-f01bed188f10.sql:600). Consequently a fully waived/zero-rated initial filing cannot submit. The later Drizzle 0071 submission patch does not replace this check.
**Smallest safe fix (proposal only):** Replace the initial payment-count gate with authoritative assessed-outstanding validation: v_fee := public.fee_assessment_ensure(_application_id, 'Submission'); IF NOT v_is_post_license AND (v_fee->>'outstanding')::numeric > 0 THEN RETURN jsonb_build_object('error','Outstanding assessed fees must be settled','code','PAYMENT_REQUIRED','http',402); END IF; Keep all authorization and form guards. Do not synthesize a payment for a waiver.

### D4 — Reconciliation can persist the wrong currency while marking a match (3 cases)
**Cases:** T08-03-A, T08-03-B, T08-03-C
**Location:** `supabase/migrations/20260829152128_065d4ced-4853-403a-b36d-f01bed188f10.sql:1038`
**Root cause:** When an item omits currency, matching compares against p.currency, but INSERT external_currency defaults to USD (line 1047). For a non-USD payment this produces MATCHED with a USD external amount despite comparing in the payment currency. The exported client input explicitly makes currency optional.
**Smallest safe fix (proposal only):** Reject missing/blank item currency before matching (22023, CURRENCY_REQUIRED); normalize once into a local v_currency and use it in both comparison and INSERT. Require a supported currency. Do not silently substitute USD or infer the bank statement currency from a payment.

### D5 — Waiver/refund decisions manufacture the checker rationale (3 cases)
**Cases:** T08-04-A, T08-04-B, T08-04-C
**Location:** `src/components/fees/FeeOperationsPanel.tsx:137-145,191-196`
**Root cause:** Approve/Reject handlers send canned reasons immediately, with no reviewer-entered rationale. Server minimum-length validation is passed by those canned strings, so the recorded decision_reason is not the reason supplied by the actual checker. Server maker-checker enforcement itself exists in fee_waiver_decide.
**Smallest safe fix (proposal only):** Replace the immediate decideFeeWaiver/decideFeeRefund calls with a confirmation dialog containing a required Reason textarea (trimmed length >=10); submit that value, not a literal. Disable while pending and preserve the dialog/error on failure. Keep the existing RPCs and fee_management.edit permission.

### D6 — Licence status changes immediately despite a future effective date (3 cases)
**Cases:** T06-06-A, T06-07-A, T06-07-C
**Location:** `supabase/migrations/20260821152804_345ec186-8201-43f3-973d-36a89725ddc1.sql:578`
**Root cause:** The command records v_effective on the decision but unconditionally updates licenses.status now. A future-dated suspension/revocation therefore changes canonical/public status before the recorded effective date. This reconfirms the effective-date portion of earlier DEF-E3-71, not its unrelated UI observations.
**Smallest safe fix (proposal only):** Smallest containment: reject future effective dates for status-changing actions until scheduling is implemented: IF new_status IS NOT NULL AND v_effective > current_date THEN RAISE EXCEPTION 'FUTURE_EFFECTIVE_DATE_NOT_SUPPORTED' USING ERRCODE='22023'; END IF; place before decision/matter writes. Full support requires pending decisions plus an idempotent effective-date worker; do not merely defer the status without tracking pending effect.

### D7 — AI analyst routing decision is writable with client-declared actor and time (3 cases)
**Cases:** T04-07-A, T04-07-B, T04-07-C
**Location:** `src/components/applications/ApplicationAiAssessmentPanel.tsx:1093-1102`
**Root cause:** persistDecision directly updates routing_decision_by and routing_decision_at. The application_ai_assessments_write policy allows application_management.edit OR workflow_action (20260721131422_e66777b5-9205-47bd-9d37-fb01b3f277b5.sql:94), whereas Accept displays application_management.approve. The update trigger only stamps updated_at; the notification trigger emits a notification, not a canonical decision audit. Thus the client can declare decision attribution/time and the server permission differs from the button.
**Smallest safe fix (proposal only):** Introduce application_ai_routing_decide(_assessment_id uuid,_decision text,_reason text) SECURITY DEFINER: derive auth.uid(), enforce a single documented permission matching both buttons, lock assessment/application, validate completed assessment and decision/reason, set actor/time server-side, insert audit_logs in the same transaction. Revoke direct UPDATE of the decision/attribution columns and update persistDecision to call this RPC. Preserve the existing notification trigger.

### D3 — Variation approval checks a different permission than the offered button (0 cases)
**Cases:** Supplemental: staff variation approval control; cross-check T06-03/T06-04 where this alternate route is used.
**Location:** `supabase/migrations/20260821152804_345ec186-8201-43f3-973d-36a89725ddc1.sql:299`
**Root cause:** Available actions offers APPROVE_VARIATION to license_management.approve (lines 82-88), but license_lifecycle_action only puts renewal approval in that permission branch. APPROVE_VARIATION falls through to workflow_action. An approve-only checker is refused; combined permissions conceal the mismatch. This is the staff variation-matter route, not evidence that the separate post-licence filing final-approval path fails.
**Smallest safe fix (proposal only):** Change ELSIF _action_key IN ('APPROVE_RENEWAL','REFUSE_RENEWAL') to include 'APPROVE_VARIATION'. Keep the available-action recheck. Add an approve-only and a workflow-only regression case.

## SUSPECT — not counted as defects

- Earlier DEF-E3-70 single-actor suspension: current adverse actions share manage_license_actions and no actor separation was found in the reviewed command. Whether maker-checker is mandatory for each adverse step needs the owner’s approved separation-of-duties policy; do not silently broaden approve authority.
- Reconciliation approval: the panel currently resolves items with a canned resolution and no separate approval interaction. Confirm whether a distinct finance reconciliation checker is required; matching itself does not post duplicate credit.
- Arrears/base reporting: no aging or conversion control was found in the reviewed fee operations page. That is not proof no reporting implementation exists elsewhere; T08-05 is blocked on the precise owner contract rather than reported as a confirmed missing feature.
- Configured post-licence services, F&P fixtures, licence conditions and notification templates/delivery require runtime configuration checks. No AML/CFT assessment changes are proposed.

## Status counts

- READY_FOR_QA: 25
- DEFECT: 15
- BLOCKED: 4
- Total: 44
- Confirmed defects: 7 (6 directly affect listed cases; 1 additional permission mismatch).
