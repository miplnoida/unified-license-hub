CREATE OR REPLACE FUNCTION public.license_action_input_requirements(_license_id uuid, _action_key text, _matter_kind text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE cfg jsonb; v_days int; v_out jsonb := '[]'::jsonb;
BEGIN
  cfg := public.license_lifecycle_config_resolve(_license_id, COALESCE(_matter_kind,'renewal'));
  v_days := COALESCE((cfg->>'representation_period_days')::int, 14);

  IF _action_key = 'ISSUE_NOTICE' THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','subject','label','Notice subject','type','text','required',true),
      jsonb_build_object('key','body','label','Notice body','type','textarea','required',true),
      jsonb_build_object('key','legal_basis','label','Legal basis','type','textarea',
        'required', COALESCE((cfg->>'legal_basis_required')::boolean, true)),
      jsonb_build_object('key','delivery_channel','label','Delivery channel','type','select','required',true,
        'options', jsonb_build_array('email','post','registered_post','hand_delivery','portal')),
      jsonb_build_object('key','notice_reference','label','Notice reference','type','text','required',false),
      jsonb_build_object('key','correspondence_thread_id','label','Correspondence thread','type','text','required',false),
      jsonb_build_object('key','representation_deadline','label',
        'Representation deadline (server default: ' || v_days || ' days)','type','date','required',false,
        'help','Leave blank to use the configured representation period.')
    );
  ELSIF _action_key = 'RECORD_REPRESENTATION' THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','summary','label','Representation summary','type','textarea','required',true),
      jsonb_build_object('key','received_via','label','Received via','type','select','required',true,
        'options', jsonb_build_array('email','post','portal','meeting','other')),
      jsonb_build_object('key','submitter_name','label','Submitted by (name)','type','text','required',true),
      jsonb_build_object('key','received_at','label','Received date','type','date','required',false,
        'help','Late status is derived by the server from the notice deadline.')
    );
  ELSIF _action_key = 'WAIVE_REPRESENTATION_PERIOD' THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','waiver_reason','label','Waiver reason','type','textarea','required',true));
  ELSIF _action_key IN ('COMPLETE_EVIDENCE_REVIEW','COMPLETE_SURRENDER_REVIEW','COMPLETE_REINSTATEMENT_VERIFICATION') THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','legal_basis','label','Legal basis','type','textarea',
        'required', COALESCE((cfg->>'legal_basis_required')::boolean, false)));
  ELSIF _action_key IN ('SUSPEND','REVOKE','REINSTATE','ACCEPT_SURRENDER','MARK_EXPIRED',
                        'REFUSE_SURRENDER','REFUSE_REINSTATEMENT') THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','legal_basis','label','Legal basis','type','textarea',
        'required', COALESCE((cfg->>'legal_basis_required')::boolean, true)),
      jsonb_build_object('key','effective_date','label','Effective date','type','date','required',true),
      jsonb_build_object('key','artifact_reference','label','Decision artifact reference','type','text','required',false));
  ELSIF _action_key IN ('BEGIN_SUSPENSION','BEGIN_REVOCATION','BEGIN_SURRENDER','BEGIN_REINSTATEMENT','BEGIN_EXPIRY_REVIEW') THEN
    v_out := jsonb_build_array(
      jsonb_build_object('key','source_kind','label','Source / trigger','type','select','required',true,
        'options', jsonb_build_array('condition_breach','prudential_matter','examination_finding','conduct_matter',
          'enforcement_case','complaint','licensing_review','entity_request','time_based_expiry','manual_referral')),
      jsonb_build_object('key','source_reference','label','Source reference','type','text','required',false),
      jsonb_build_object('key','legal_basis','label','Legal basis','type','textarea','required',false),
      jsonb_build_object('key','team','label','Owning team','type','text','required',false),
      jsonb_build_object('key','due_at','label','Target completion date','type','date','required',false));
  END IF;

  RETURN v_out;
END $function$
;
