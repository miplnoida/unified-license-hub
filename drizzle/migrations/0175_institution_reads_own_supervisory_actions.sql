CREATE OR REPLACE FUNCTION public.my_supervisory_actions()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'not authenticated' USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
             'id', a.id, 'action_reference', a.action_reference, 'title', a.title, 'description', a.description,
             'action_type', a.action_type, 'severity', a.severity, 'due_date', a.due_date, 'status', a.status,
             'evidence_required', a.evidence_required, 'review_status', a.review_status, 'review_notes', a.review_notes,
             'reviewed_at', a.reviewed_at, 'closed_at', a.closed_at, 'entity_id', a.entity_id,
             'licensees', jsonb_build_object('name', l.name))
           ORDER BY a.due_date NULLS LAST, a.created_at), '[]'::jsonb)
      FROM public.prudential_actions a
      JOIN public.licensees l ON l.id = a.entity_id
     WHERE public.is_prudential_action_entity_user(v_uid, a.id)
       AND a.action_type NOT IN ('enforcement_referral', 'monitoring')
       AND a.status <> 'cancelled');
END $function$;

REVOKE ALL ON FUNCTION public.my_supervisory_actions() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_supervisory_actions() TO authenticated;