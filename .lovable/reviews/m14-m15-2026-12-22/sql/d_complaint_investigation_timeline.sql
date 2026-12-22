-- Investigation activity list failed (text = uuid): the audit log stores the record id as text.
CREATE OR REPLACE FUNCTION public.complaint_investigation_timeline(_complaint_id uuid, _limit integer DEFAULT 200)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.mc03_guard(_complaint_id,'view');
  RETURN coalesce((
    SELECT jsonb_agg(t ORDER BY (t->>'occurred_at') DESC) FROM (
      SELECT jsonb_build_object('occurred_at', al.created_at, 'event_type', al.action,
                                'actor_id', al.user_id, 'detail', al.new_value, 'source','AUDIT') AS t
        FROM public.audit_logs al
       WHERE al.entity_type='complaint' AND al.entity_id=_complaint_id::text
      UNION ALL
      SELECT jsonb_build_object('occurred_at', h.occurred_at, 'event_type','allegation.'||lower(h.event_type),
                                'actor_id', h.actor_id,
                                'detail', jsonb_build_object('allegation_id',h.allegation_id,'rationale',h.rationale),
                                'source','ALLEGATION')
        FROM public.complaint_allegation_history h WHERE h.complaint_id=_complaint_id
      UNION ALL
      SELECT jsonb_build_object('occurred_at', re.occurred_at, 'event_type','representation.'||lower(re.event_type),
                                'actor_id', re.actor_id, 'detail', re.detail, 'source','REPRESENTATION')
        FROM public.complaint_representation_events re WHERE re.complaint_id=_complaint_id
      UNION ALL
      SELECT jsonb_build_object('occurred_at', cc.created_at, 'event_type','correspondence.'||cc.direction,
                                'actor_id', cc.author_id,
                                'detail', jsonb_build_object('subject',cc.subject), 'source','CORRESPONDENCE')
        FROM public.complaint_correspondence cc WHERE cc.complaint_id=_complaint_id
      LIMIT greatest(coalesce(_limit,200),1)
    ) s), '[]'::jsonb);
END; $function$

;
