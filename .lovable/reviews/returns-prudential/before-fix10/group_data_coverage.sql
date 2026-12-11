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
BEGIN
  SELECT COUNT(*) INTO v_total
    FROM public.financial_group_members m
   WHERE m.group_id = _group_id AND m.consolidation_treatment <> 'excluded'
     AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE);

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'licensee_id', m.licensee_id,
           'name', l.name,
           'reason', 'no_return_data_for_period')), '[]'::jsonb),
         COUNT(*)
    INTO v_missing, v_missing_count
    FROM public.financial_group_members m
    JOIN public.licensees l ON l.id = m.licensee_id
   WHERE m.group_id = _group_id AND m.consolidation_treatment <> 'excluded'
     AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE)
     AND NOT EXISTS (
       SELECT 1
         FROM public.group_member_ratios(_group_id, _period_key) r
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
