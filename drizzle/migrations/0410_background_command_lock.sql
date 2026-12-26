-- Background commands ran for any signed-in person who called them directly. They are used only by
-- other database commands and trusted jobs, which keep working because those run with their own rights.
REVOKE EXECUTE ON FUNCTION public._assert_complaint_fresh(uuid,timestamp with time zone) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._assert_complaint_fresh(uuid,timestamp with time zone) TO service_role;
REVOKE EXECUTE ON FUNCTION public._resolve_effective_regulator(uuid,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._resolve_effective_regulator(uuid,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.address_master_data_iso2(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.address_master_data_iso2(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.address_master_data_label(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.address_master_data_label(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.appeal_latest_snapshot(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.appeal_latest_snapshot(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.appeal_panel_quorum_feasibility(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.appeal_panel_quorum_feasibility(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.application_ids_for_licensee(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_ids_for_licensee(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.application_is_initial_licence(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_is_initial_licence(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.application_request_kind(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_request_kind(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.assert_nonproduction(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.assert_nonproduction(text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.audit_document_reason(jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.audit_document_reason(jsonb) TO service_role;
REVOKE EXECUTE ON FUNCTION public.audit_document_review_status(jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.audit_document_review_status(jsonb) TO service_role;
REVOKE EXECUTE ON FUNCTION public.audit_step_assignee_label(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.audit_step_assignee_label(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.build_workflow_snapshot(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.build_workflow_snapshot(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.check_approval_blocked(text,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.check_approval_blocked(text,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.complaint_jurisdiction_resolve_rule_set(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complaint_jurisdiction_resolve_rule_set(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.complaint_jurisdiction_sla(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complaint_jurisdiction_sla(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.complaint_outcome_gate(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complaint_outcome_gate(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.complaint_triage_gate_ok(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complaint_triage_gate_ok(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.conduct_evidence_pack_facts(text,uuid,text,uuid[],date,date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.conduct_evidence_pack_facts(text,uuid,text,uuid[],date,date) TO service_role;
REVOKE EXECUTE ON FUNCTION public.conduct_mi_scope_header(uuid[],date,date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.conduct_mi_scope_header(uuid[],date,date) TO service_role;
REVOKE EXECUTE ON FUNCTION public.correspondence_route_decide(text,text,text,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.correspondence_route_decide(text,text,text,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.currency_is_supported(text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.currency_is_supported(text,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.current_workflow_step_for(text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.current_workflow_step_for(text,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.dms_resolve_source_entity(text,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.dms_resolve_source_entity(text,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.dms_storage_path_disposed(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.dms_storage_path_disposed(text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.enforcement_resolve_source(text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.enforcement_resolve_source(text,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.engine_rule_is_executable(uuid,date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.engine_rule_is_executable(uuid,date) TO service_role;
REVOKE EXECUTE ON FUNCTION public.engine_rule_validate_payload(jsonb,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.engine_rule_validate_payload(jsonb,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.entity_currency_approval_mode(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_currency_approval_mode(uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.entity_follow_merge(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_follow_merge(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.entity_regulator_bodies(uuid,date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_regulator_bodies(uuid,date) TO service_role;
REVOKE EXECUTE ON FUNCTION public.entity_regulator_body_related(uuid,uuid,date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_regulator_body_related(uuid,uuid,date) TO service_role;
REVOKE EXECUTE ON FUNCTION public.entity_regulator_body_resolve(uuid,date,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_regulator_body_resolve(uuid,date,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.entity_reporting_currency_resolve(uuid,date,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_reporting_currency_resolve(uuid,date,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.entity_reporting_regulator(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_reporting_regulator(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.entity_resolution_requires_maker_checker(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.entity_resolution_requires_maker_checker(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.escalation_business_deadline(uuid,timestamp with time zone,integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.escalation_business_deadline(uuid,timestamp with time zone,integer) TO service_role;
REVOKE EXECUTE ON FUNCTION public.escalation_deadline(uuid,timestamp with time zone,integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.escalation_deadline(uuid,timestamp with time zone,integer) TO service_role;
REVOKE EXECUTE ON FUNCTION public.escalation_tier_config(uuid,integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.escalation_tier_config(uuid,integer) TO service_role;
REVOKE EXECUTE ON FUNCTION public.evaluate_complaint_escalations(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.evaluate_complaint_escalations(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.evaluate_complaint_escalations_v2(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.evaluate_complaint_escalations_v2(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.examination_is_prudential(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.examination_is_prudential(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.examination_lead_eligible(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.examination_lead_eligible(uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fee_assessment_outstanding(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fee_assessment_outstanding(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fee_event_regulator(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fee_event_regulator(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.form_template_awaiting_start(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.form_template_awaiting_start(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fp_assessment_regulators(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fp_assessment_regulators(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fp_individual_regulators(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fp_individual_regulators(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fp_licensing_outcome(text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fp_licensing_outcome(text,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fp_person_link_candidates(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fp_person_link_candidates(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fp_run_is_conclusive(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fp_run_is_conclusive(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fx_base_currency(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fx_base_currency(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fx_rate_usage_count(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fx_rate_usage_count(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fx_reporting_currency(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fx_reporting_currency(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.group_member_ratios(uuid,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.group_member_ratios(uuid,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.integration_fallback_metrics(integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.integration_fallback_metrics(integer) TO service_role;
REVOKE EXECUTE ON FUNCTION public.intragroup_exposure_matrix(uuid,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.intragroup_exposure_matrix(uuid,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.license_grace_days(uuid,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_grace_days(uuid,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.license_ids_for_licensee(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_ids_for_licensee(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.license_is_certification_scoped(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_is_certification_scoped(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.license_lifecycle_gates(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_lifecycle_gates(uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.license_lifecycle_policy(uuid,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_lifecycle_policy(uuid,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.license_regulator_of(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_regulator_of(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.license_verification_template_resolve(uuid,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_verification_template_resolve(uuid,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.mc03_guard(uuid,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mc03_guard(uuid,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.mc03_require_gate(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mc03_require_gate(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.mc_complaint_derive_phase_event(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mc_complaint_derive_phase_event(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.monetary_base_currency(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.monetary_base_currency(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.normalize_entity_identifier(uuid,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.normalize_entity_identifier(uuid,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.notification_template_placeholder_check(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.notification_template_placeholder_check(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.onboarding_evaluate_alert_rules(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.onboarding_evaluate_alert_rules(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.post_license_change_items(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_change_items(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.post_license_effect_key(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_effect_key(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.post_license_fee_assessment(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_fee_assessment(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.post_license_fp_satisfied(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_fp_satisfied(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.post_license_lifecycle_input(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_lifecycle_input(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.prudential_resolve_threshold(text,uuid,date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prudential_resolve_threshold(text,uuid,date) TO service_role;
REVOKE EXECUTE ON FUNCTION public.public_entity_register_detail(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.public_entity_register_detail(text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.rdm_promote_default_policy(text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.rdm_promote_default_policy(text,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.regulator_mandate_enforcement_active(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.regulator_mandate_enforcement_active(uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.regulator_mandate_supports(uuid,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.regulator_mandate_supports(uuid,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.regulator_mandate_supports(uuid,uuid,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.regulator_mandate_supports(uuid,uuid,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.regulatory_service_task_execution(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.regulatory_service_task_execution(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.resolve_complaint_intake_regulator(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_complaint_intake_regulator(uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.resolve_effective_threshold(uuid,text,date,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_effective_threshold(uuid,text,date,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.resolve_post_license_intake_context(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_post_license_intake_context(uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.resolve_registration_workflow(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_registration_workflow(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.resolve_work_allocation_policy(uuid,uuid,uuid,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_work_allocation_policy(uuid,uuid,uuid,uuid,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.sector_effective_id(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sector_effective_id(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.sla_add_duration(timestamp with time zone,numeric,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_add_duration(timestamp with time zone,numeric,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.sla_stage_complete(uuid,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_stage_complete(uuid,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.sla_stage_pause(text,uuid,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_stage_pause(text,uuid,text,jsonb) TO service_role;
REVOKE EXECUTE ON FUNCTION public.sla_stage_resume(text,uuid,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_stage_resume(text,uuid,text,jsonb) TO service_role;
REVOKE EXECUTE ON FUNCTION public.wb_require(text,text,uuid,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.wb_require(text,text,uuid,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.claim_email_retry_batch(integer,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_email_retry_batch(integer,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.claim_notification_event_queue(integer,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_notification_event_queue(integer,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.ensure_submission_acknowledgement(uuid,text,text,text,text,boolean) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ensure_submission_acknowledgement(uuid,text,text,text,text,boolean) TO service_role;
REVOKE EXECUTE ON FUNCTION public.evaluate_all_complaint_escalations() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.evaluate_all_complaint_escalations() TO service_role;
REVOKE EXECUTE ON FUNCTION public.institution_regulator_ids(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.institution_regulator_ids(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.integration_resolve_connection(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.integration_resolve_connection(text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.notification_recent_cron_failures(integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.notification_recent_cron_failures(integer) TO service_role;
REVOKE EXECUTE ON FUNCTION public.notification_recipients_for_role(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.notification_recipients_for_role(text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.onboarding_form_first_resolve_service(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.onboarding_form_first_resolve_service(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.set_acknowledgement_delivery_state(uuid,text,text,text,text,text,text,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.set_acknowledgement_delivery_state(uuid,text,text,text,text,text,text,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.sla_stage_mark_breached(uuid,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_stage_mark_breached(uuid,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.sla_stage_mark_escalated(uuid,integer,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_stage_mark_escalated(uuid,integer,text) TO service_role;
REVOKE EXECUTE ON FUNCTION public.fee_assessment_resolve_lines(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fee_assessment_resolve_lines(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.generate_complaint_duplicate_candidates(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.generate_complaint_duplicate_candidates(uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.sla_stage_open(text,text,uuid,uuid,uuid,text,timestamp with time zone) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_stage_open(text,text,uuid,uuid,uuid,text,timestamp with time zone) TO service_role;
REVOKE EXECUTE ON FUNCTION public.sla_stage_open(text,text,uuid,uuid,uuid,text,timestamp with time zone,numeric,uuid,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sla_stage_open(text,text,uuid,uuid,uuid,text,timestamp with time zone,numeric,uuid,text,jsonb) TO service_role;

-- Commands the staff screens call directly now refuse everyone outside the regulator's staff.
CREATE OR REPLACE FUNCTION public.appeal_participation_status(_appeal_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE s public.license_appeal_panel_snapshots;
        v_roster int; v_part int; v_allow int; v_dismiss int; v_abstain int; v_recused int;
BEGIN
  IF NOT (auth.uid() IS NULL OR public.is_internal_staff(auth.uid())) THEN
    RAISE EXCEPTION 'You do not have access to this information.' USING ERRCODE = '42501';
  END IF;
  s := public.appeal_latest_snapshot(_appeal_id);
  IF s.id IS NULL THEN RETURN jsonb_build_object('has_panel',false); END IF;
  SELECT count(*) INTO v_roster FROM jsonb_array_elements(s.member_roster) r WHERE (r->>'is_voting')::boolean;
  SELECT count(*) FILTER (WHERE attendance='attended' AND is_voting AND NOT conflict_declared),
         count(*) FILTER (WHERE vote='allow'),
         count(*) FILTER (WHERE vote='dismiss'),
         count(*) FILTER (WHERE vote='abstain'),
         count(*) FILTER (WHERE attendance='recused' OR conflict_declared)
    INTO v_part, v_allow, v_dismiss, v_abstain, v_recused
    FROM public.license_appeal_participation WHERE appeal_id=_appeal_id;
  RETURN jsonb_build_object(
    'has_panel',true,'snapshot_id',s.id,'quorum',s.quorum,'decision_rule',s.decision_rule,
    'roster_voting',v_roster,'participating_voters',coalesce(v_part,0),
    'votes_allow',coalesce(v_allow,0),'votes_dismiss',coalesce(v_dismiss,0),
    'votes_abstain',coalesce(v_abstain,0),'recused',coalesce(v_recused,0),
    'quorum_met', coalesce(v_part,0) >= s.quorum);
END; $function$
;

CREATE OR REPLACE FUNCTION public.application_blockers(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_gates jsonb; v_out jsonb := '[]'::jsonb; g jsonb; v_fp jsonb;
BEGIN
  IF NOT (auth.uid() IS NULL OR public.is_internal_staff(auth.uid())) THEN
    RAISE EXCEPTION 'You do not have access to this information.' USING ERRCODE = '42501';
  END IF;
  v_gates := public.decision_gate_status(_application_id);
  FOR g IN SELECT * FROM jsonb_array_elements(coalesce(v_gates->'gates', '[]'::jsonb)) LOOP
    IF (g->>'blocking')::boolean AND NOT (g->>'passed')::boolean THEN
      v_out := v_out || jsonb_build_array(jsonb_build_object(
        'code', g->>'key', 'label', g->>'label', 'detail', g->>'detail',
        'href', '/applications/' || _application_id));
    END IF;
  END LOOP;

  v_fp := public.application_fp_gate(_application_id);
  IF coalesce((v_fp->>'blocking')::boolean, false) THEN
    v_out := v_out || jsonb_build_array(jsonb_build_object(
      'code', 'fit_and_proper',
      'label', 'Fit & Proper assessment outstanding',
      'detail', (v_fp->>'pending') || ' pending, ' || (v_fp->>'adverse') || ' adverse',
      'href', '/applications/' || _application_id));
  END IF;
  RETURN v_out;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.conduct_ai_insight_refresh_staleness(_insight_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _row public.conduct_ai_insights;
  _fp text;
  _state text;
BEGIN
  IF NOT (auth.uid() IS NULL OR (public.is_internal_staff(auth.uid()) AND public.has_permission(auth.uid(), 'market_conduct', 'view'))) THEN
    RAISE EXCEPTION 'You do not have access to this information.' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO _row FROM public.conduct_ai_insights WHERE id = _insight_id;
  IF _row.id IS NULL THEN
    RAISE EXCEPTION 'insight_not_found' USING ERRCODE = 'P0002';
  END IF;

  _fp := public.conduct_360_fingerprint(
           public.conduct_360_snapshot(_row.entity_id, _row.window_start, _row.window_end));
  _state := CASE WHEN _fp = _row.snapshot_fingerprint THEN 'CURRENT' ELSE 'STALE' END;

  UPDATE public.conduct_ai_insights
     SET staleness_state = _state, staleness_checked_at = now()
   WHERE id = _insight_id;

  RETURN jsonb_build_object(
    'insight_id', _insight_id,
    'staleness_state', _state,
    'recorded_fingerprint', _row.snapshot_fingerprint,
    'current_fingerprint', _fp,
    'checked_at', now()
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION public.conduct_intel_ai_refresh_staleness(_insight_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _row public.conduct_ai_insights; _ctx jsonb; _fp text; _state text; _days integer;
BEGIN
  IF NOT (auth.uid() IS NULL OR (public.is_internal_staff(auth.uid()) AND public.has_permission(auth.uid(), 'market_conduct', 'view'))) THEN
    RAISE EXCEPTION 'You do not have access to this information.' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO _row FROM public.conduct_ai_insights WHERE id = _insight_id;
  IF _row.id IS NULL THEN
    RAISE EXCEPTION 'insight_not_found' USING ERRCODE = 'P0002';
  END IF;
  IF _row.subject_type = 'entity' THEN
    RETURN public.conduct_ai_insight_refresh_staleness(_insight_id);
  END IF;

  _days := GREATEST(1, (_row.window_end - _row.window_start));
  _ctx := public.conduct_intel_ai_context(
            _row.use_case_code, _row.subject_type, _row.subject_key,
            _row.emerging_risk_id, _row.sector_id, _days, _row.regulator_id);
  _fp := _ctx ->> 'input_fingerprint';
  _state := CASE WHEN _fp = _row.snapshot_fingerprint THEN 'CURRENT' ELSE 'STALE' END;

  UPDATE public.conduct_ai_insights
     SET staleness_state = _state, staleness_checked_at = now()
   WHERE id = _insight_id;

  RETURN jsonb_build_object('insight_id', _insight_id, 'staleness_state', _state,
                            'recorded_fingerprint', _row.snapshot_fingerprint,
                            'current_fingerprint', _fp, 'checked_at', now());
END $function$
;

CREATE OR REPLACE FUNCTION public.group_data_coverage(_group_id uuid, _period_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_total int := 0;
  v_missing jsonb := '[]'::jsonb;
  v_missing_count int := 0;
  v_end date := public.group_period_end(_group_id, _period_key);
BEGIN
  IF NOT (auth.uid() IS NULL OR (public.is_internal_staff(auth.uid()) AND public.has_permission(auth.uid(), 'prudential_supervision', 'view'))) THEN
    RAISE EXCEPTION 'You do not have access to this information.' USING ERRCODE = '42501';
  END IF;
  SELECT COUNT(*) INTO v_total
    FROM public.financial_group_members m
   WHERE m.group_id = _group_id AND m.consolidation_treatment IN ('full', 'proportional')
     AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE);

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'licensee_id', m.licensee_id,
           'name', l.name,
           'reason', CASE WHEN v_end IS NULL OR NOT EXISTS (
                            SELECT 1 FROM public.return_filings f
                              JOIN public.reporting_periods rp ON rp.id = f.reporting_period_id
                             WHERE f.entity_id = m.licensee_id AND f.status <> 'WITHDRAWN'
                               AND rp.period_end = v_end)
                          THEN 'no_reporting_period_for_end_date'
                          ELSE 'no_accepted_return' END,
           'period_end', v_end) ORDER BY l.name), '[]'::jsonb),
         COUNT(*)
    INTO v_missing, v_missing_count
    FROM public.financial_group_members m
    JOIN public.licensees l ON l.id = m.licensee_id
   WHERE m.group_id = _group_id AND m.consolidation_treatment IN ('full', 'proportional')
     AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE)
     AND NOT EXISTS (
       SELECT 1
         FROM public.group_member_accepted_values(_group_id, _period_key) r
        WHERE r.licensee_id = m.licensee_id);

  RETURN jsonb_build_object(
    'members_total', v_total,
    'members_missing', v_missing_count,
    'members_with_data', GREATEST(v_total - v_missing_count, 0),
    'excluded_members', v_missing,
    'data_state', CASE
      WHEN v_total = 0 OR v_missing_count >= v_total THEN 'NO_GROUP_DATA'
      WHEN v_missing_count > 0 THEN 'PARTIAL_GROUP_DATA'
      ELSE 'COMPLETE_GROUP_DATA' END);
END $function$
;

CREATE OR REPLACE FUNCTION public.prudential_assessment_finalisation_gaps(_assessment_id uuid)
 RETURNS text[]
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_sector uuid;
  v_codes text[];
  v_gaps text[];
BEGIN
  IF NOT (auth.uid() IS NULL OR public.is_internal_staff(auth.uid())) THEN
    RAISE EXCEPTION 'You do not have access to this information.' USING ERRCODE = '42501';
  END IF;
  SELECT l.sector_id INTO v_sector
    FROM public.prudential_assessments a
    JOIN public.licensees l ON l.id = a.entity_id
   WHERE a.id = _assessment_id;

  SELECT ARRAY_AGG(code ORDER BY sort_order)
    INTO v_codes
    FROM public.prudential_assessment_components
   WHERE is_active
     AND sector_id IS NOT DISTINCT FROM v_sector;

  IF v_codes IS NULL THEN
    SELECT ARRAY_AGG(code ORDER BY sort_order)
      INTO v_codes
      FROM public.prudential_assessment_components
     WHERE is_active AND sector_id IS NULL;
  END IF;

  IF v_codes IS NULL THEN
    RETURN ARRAY[]::text[];
  END IF;

  SELECT ARRAY_AGG(c ORDER BY c)
    INTO v_gaps
    FROM UNNEST(v_codes) AS c
   WHERE NOT EXISTS (
     SELECT 1 FROM public.prudential_assessment_component_ratings r
      WHERE r.assessment_id = _assessment_id
        AND r.component_code = c
        AND r.rating IS NOT NULL
        AND btrim(r.rating) <> ''
   );

  RETURN COALESCE(v_gaps, ARRAY[]::text[]);
END $function$
;

CREATE OR REPLACE FUNCTION public.conduct_closure_readiness(_investigation_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'unfinalised_interviews', (
      SELECT count(*) FROM public.conduct_interviews i
      WHERE i.investigation_id = _investigation_id
        AND coalesce(i.status,'') NOT IN ('recorded','cancelled')),
    'evidence_count', (
      SELECT count(*) FROM public.conduct_evidence e
      WHERE e.investigation_id = _investigation_id),
    'open_actions', (
      SELECT count(*) FROM (SELECT * FROM public.conduct_actions WHERE ((SELECT public.conduct_sees_all()) OR entity_id IS NULL OR entity_id=ANY((SELECT public.conduct_visible_entity_ids())::uuid[]))) a
      WHERE a.source_module = 'investigation' AND a.source_id = _investigation_id
        AND a.status IN ('open','in_progress')),
    'has_enforcement_link', (
      SELECT EXISTS (SELECT 1 FROM public.conduct_investigation_closures c
                     WHERE c.investigation_id = _investigation_id
                       AND c.status IN ('draft','pending_approval')
                       AND c.enforcement_action_id IS NOT NULL))
  )
  WHERE (auth.uid() IS NULL OR public.is_internal_staff(auth.uid()))
$function$
;

CREATE OR REPLACE FUNCTION public.thematic_review_closure_readiness(_review_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'published_report_id', (SELECT r.id FROM public.thematic_review_reports r
       WHERE r.review_id=_review_id AND r.status='published' ORDER BY r.version DESC LIMIT 1),
    'unverified_actions', (SELECT count(*) FROM public.thematic_review_actions a
       WHERE a.review_id=_review_id AND a.status NOT IN ('waived','cancelled')
         AND a.verification_status <> 'verified'),
    'open_findings', (SELECT count(*) FROM public.thematic_review_findings f
       WHERE f.review_id=_review_id AND f.status='draft'),
    'pending_letters', (SELECT count(*) FROM public.thematic_review_letters l
       WHERE l.review_id=_review_id AND l.status <> 'dispatched')
  )
  WHERE (auth.uid() IS NULL OR public.is_internal_staff(auth.uid()))
$function$
;

CREATE OR REPLACE FUNCTION public.entity_registry_entity_dto(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'source', 'LOCAL',
    'entity_id', l.id,
    'legal_name', COALESCE(o.legal_name, l.name),
    'display_name', COALESCE(o.display_name, l.name),
    'lifecycle', ls.key,
    'lifecycle_label', ls.label,
    'identity_status', ist.key,
    'identity_status_label', ist.label,
    'merged_into_entity_id', l.merged_into_entity_id,
    'sector_id', l.sector_id,
    'sector_name', sec.name,
    'sector_code', sec.code,
    'assigned_supervisor_id', l.assigned_supervisor_id,
    'identifiers', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'type', t.key, 'label', t.label, 'value', ei.identifier_value,
        'normalized_value', ei.normalized_value,
        'verification_status', ei.verification_status,
        'is_primary', ei.is_primary) ORDER BY t.sort_order)
      FROM public.entity_identifiers ei
      JOIN public.entity_identifier_types t ON t.id = ei.identifier_type_id
      WHERE ei.entity_id = l.id AND (ei.effective_to IS NULL OR ei.effective_to > now())
    ), '[]'::jsonb),
    'licences', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'license_id', lic.id, 'license_number', lic.license_number,
        'license_type', lic.license_type, 'status', lic.status,
        'valid_until', lic.valid_until, 'is_primary', el.is_primary,
        'effective_from', el.effective_from) ORDER BY el.effective_from DESC)
      FROM public.entity_licenses el
      JOIN public.licenses lic ON lic.id = el.license_id
      WHERE el.entity_id = l.id
    ), '[]'::jsonb),
    'external_references', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'external_entity_id', x.external_entity_id,
        'verification_status', x.verification_status,
        'is_authoritative', x.is_authoritative,
        'last_verified_at', x.last_verified_at))
      FROM public.entity_external_references x
      WHERE x.entity_id = l.id AND (x.effective_to IS NULL OR x.effective_to > now())
    ), '[]'::jsonb)
  )
  FROM public.licensees l
  LEFT JOIN public.organizations o ON o.party_id = l.party_id
  LEFT JOIN public.lifecycle_stages ls ON ls.id = l.lifecycle_stage_id
  LEFT JOIN public.entity_identity_statuses ist ON ist.id = l.identity_status_id
  LEFT JOIN public.sectors sec ON sec.id = l.sector_id
  WHERE l.id = _entity_id
    AND (auth.uid() IS NULL OR public.is_internal_staff(auth.uid()) OR public.can_current_user_access_licensee(l.id));
$function$
;

CREATE OR REPLACE FUNCTION public.list_complaint_assignment_teams(_regulator_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(team text, complaint_count bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT assigned_team AS team, count(*)::bigint AS complaint_count
    FROM public.complaints
   WHERE (auth.uid() IS NULL OR public.is_internal_staff(auth.uid()))
     AND assigned_team IS NOT NULL
     AND btrim(assigned_team) <> ''
     AND (_regulator_id IS NULL OR regulator_id = _regulator_id)
   GROUP BY assigned_team
   ORDER BY assigned_team;
$function$
;

