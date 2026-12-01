CREATE OR REPLACE FUNCTION public.examination_create(_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _id uuid; _after jsonb; _eng text; _lead uuid; _lead_name text; _tm uuid;
BEGIN
  _uid := public.conduct_require('prudential_supervision','manage_examination');
  IF nullif(_payload->>'entity_id','') IS NULL THEN
    RAISE EXCEPTION 'entity_id is required' USING ERRCODE='22023';
  END IF;

  _eng := upper(btrim(coalesce(nullif(_payload->>'engagement_type',''), nullif(_payload->>'examination_type',''), '')));
  IF _eng = '' THEN
    RAISE EXCEPTION 'an engagement type is required' USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM jsonb_array_elements(public.supervisory_engagement_types()) AS t(v)
    WHERE t.v->>'value' = _eng
  ) THEN
    RAISE EXCEPTION 'engagement_type_not_canonical: % is not an official examination engagement type', _eng
      USING ERRCODE='22023';
  END IF;

  INSERT INTO public.examinations (entity_id, regulator_id, sector_id, title, examination_type, engagement_type,
        stage, risk_rating, period_under_review_start, period_under_review_end, fieldwork_start, fieldwork_end,
        lead_examiner_id, created_by, origin_provenance)
  VALUES ((_payload->>'entity_id')::uuid, nullif(_payload->>'regulator_id','')::uuid, nullif(_payload->>'sector_id','')::uuid,
          nullif(_payload->>'title',''), _eng, _eng,
          coalesce(nullif(_payload->>'stage',''),'planned'), nullif(_payload->>'risk_rating',''),
          nullif(_payload->>'period_under_review_start','')::date, nullif(_payload->>'period_under_review_end','')::date,
          nullif(_payload->>'fieldwork_start','')::date, nullif(_payload->>'fieldwork_end','')::date,
          coalesce(nullif(_payload->>'lead_examiner_id','')::uuid, _uid), _uid, 'GOVERNED')
  RETURNING id, lead_examiner_id INTO _id, _lead;

  -- DEF-E3-54: the lead examiner recorded on the examination is also its first team member,
  -- so the case team can be administered without a Super Admin.
  IF _lead IS NOT NULL AND public.is_internal_staff(_lead) THEN
    SELECT coalesce(full_name, email) INTO _lead_name FROM public.profiles WHERE id = _lead;
    INSERT INTO public.examination_team_members (examination_id, user_id, member_name, team_role, created_by)
    VALUES (_id, _lead, coalesce(_lead_name, 'Lead examiner'), 'lead_examiner', _uid)
    RETURNING id INTO _tm;
    PERFORM public.prudential_audit_event('examination_team_member_added','examination_team_member',_tm,
      NULL, jsonb_build_object('examination_id',_id,'user_id',_lead,'member_name',coalesce(_lead_name,'Lead examiner'),'team_role','lead_examiner','source','examination_create'),
      jsonb_build_object('examination_id',_id,'module','examinations'),
      NULL, 'CREATE'::public.compliance_audit_action);
  END IF;

  SELECT to_jsonb(e) INTO _after FROM public.examinations e WHERE e.id=_id;
  PERFORM public.prudential_audit_event('examination_created','examination',_id,
    NULL, _after, jsonb_build_object('examination_id',_id,'entity_id',(_payload->>'entity_id')::uuid),
    NULL, 'CREATE'::public.compliance_audit_action);
  RETURN _after;
END; $function$;