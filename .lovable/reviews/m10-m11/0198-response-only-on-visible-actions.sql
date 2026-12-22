-- An institution user may respond only to an action shown in its own list; internal monitoring and
-- enforcement-referral actions are refused exactly like another institution's action.
CREATE OR REPLACE FUNCTION public.submit_prudential_action_response(_action_id uuid, _narrative text, _document_ids uuid[] DEFAULT '{}'::uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid();
        _a public.prudential_actions;
        _resp public.prudential_action_responses;
BEGIN
  IF _uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHENTICATED');
  END IF;
  SELECT * INTO _a FROM public.prudential_actions WHERE id = _action_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Action not found','code','NOT_FOUND');
  END IF;
  IF NOT public.prudential_action_visible_to_institution_user(_uid, _action_id)
     AND NOT (_a.status = 'cancelled' AND _a.action_type NOT IN ('enforcement_referral','monitoring')
              AND public.is_prudential_action_entity_user(_uid, _action_id)) THEN
    RETURN jsonb_build_object('error','Only users of the regulated entity may respond to this action','code','FORBIDDEN');
  END IF;
  IF _a.status IN ('completed','waived','cancelled') THEN
    RETURN jsonb_build_object('error','Action is closed','code','CLOSED');
  END IF;
  IF _narrative IS NULL OR length(trim(_narrative)) < 5 THEN
    RETURN jsonb_build_object('error','A response narrative of at least 5 characters is required','code','VALIDATION');
  END IF;
  IF _a.evidence_required AND COALESCE(array_length(_document_ids,1),0) = 0 THEN
    RETURN jsonb_build_object('error','This action requires supporting evidence documents','code','EVIDENCE_REQUIRED');
  END IF;

  INSERT INTO public.prudential_action_responses(action_id, kind, narrative, evidence_document_ids, submitted_by)
  VALUES (_action_id, 'entity_response', trim(_narrative), COALESCE(_document_ids,'{}'::uuid[]), _uid)
  RETURNING * INTO _resp;

  UPDATE public.prudential_actions
     SET status = 'awaiting_review',
         review_status = 'awaiting_review',
         review_notes = NULL,
         reviewed_by = NULL,
         reviewed_at = NULL,
         updated_at = now()
   WHERE id = _action_id;

  INSERT INTO public.prudential_action_events(action_id, event_type, from_status, to_status, actor_id, reason, metadata)
  VALUES (_action_id, 'entity_response_submitted', _a.status, 'awaiting_review', _uid, NULL,
          jsonb_build_object('response_id', _resp.id, 'document_count', COALESCE(array_length(_document_ids,1),0)));

  RETURN jsonb_build_object('ok', true, 'response_id', _resp.id);
END $function$;
