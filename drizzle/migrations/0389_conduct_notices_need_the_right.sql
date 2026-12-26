-- Conduct notices go only to staff who may open conduct records; an institution's onboarding activity (people's addresses) needs that institution's regulator.
CREATE OR REPLACE FUNCTION public.record_notice_recipients(_type text, _id text, _users uuid[])
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT COALESCE((SELECT array_agg(u) FROM unnest(_users) u WHERE public.staff_record_in_scope(u, _type, _id)
   AND (NOT (lower(COALESCE(_type,'')) LIKE 'fp\_%' OR lower(COALESCE(_type,'')) LIKE 'fit\_and\_proper%')
        OR NOT public.is_internal_staff(u) OR public.has_permission(u,'fit_and_proper','view'))
   AND (lower(COALESCE(_type,'')) NOT LIKE 'conduct%' OR NOT public.is_internal_staff(u)
        OR public.has_permission(u,'market_conduct','view') OR public.has_permission(u,'market_conduct_investigation','view') OR public.has_permission(u,'conduct_investigations','view'))), '{}'::uuid[]) $function$;
CREATE OR REPLACE FUNCTION public.entity_onboarding_activity(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v jsonb;
BEGIN
  IF NOT public.onboarding_can_view_audit(auth.uid()) OR NOT public.institution_in_scope(auth.uid(),_entity_id,'case') THEN
    RAISE EXCEPTION 'Not permitted to read onboarding activity' USING ERRCODE='42501';
  END IF;
  SELECT jsonb_build_object(
    'identity_matches', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'event_reference', e.event_reference, 'occurred_at', e.occurred_at,
        'searched_legal_name', e.searched_legal_name, 'outcome', e.resolution_outcome,
        'match_basis', e.match_basis, 'journey_type', e.journey_type,
        'user_email', COALESCE(p.email, plu.email), 'follow_up_action', e.follow_up_action)
        ORDER BY e.occurred_at DESC)
      FROM public.entity_identity_resolution_events e
      LEFT JOIN public.profiles p ON p.id = e.user_id
      LEFT JOIN public.pre_license_users plu ON plu.id = e.user_id
      WHERE e.matched_entity_id = _entity_id OR _entity_id = ANY(e.candidate_entity_ids)), '[]'::jsonb),
    'membership_requests', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', m.id, 'status', m.status, 'requested_at', m.requested_at, 'approved_at', m.approved_at,
        'user_email', COALESCE(p.email, plu.email), 'role', r.label) ORDER BY m.requested_at DESC)
      FROM public.entity_user_memberships m
      LEFT JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
      LEFT JOIN public.profiles p ON p.id = m.user_id
      LEFT JOIN public.pre_license_users plu ON plu.id = m.user_id
      WHERE m.entity_id = _entity_id), '[]'::jsonb),
    'resolution_cases', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('id', c.id, 'case_number', c.case_number, 'status', c.status,
        'outcome', c.outcome, 'subject_name', c.subject_name, 'created_at', c.created_at) ORDER BY c.created_at DESC)
      FROM public.entity_resolution_cases c WHERE c.resolved_entity_id = _entity_id), '[]'::jsonb))
  INTO v;
  RETURN v;
END $function$;
