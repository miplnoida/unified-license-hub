CREATE OR REPLACE FUNCTION public.prudential_group_periods(_group_id uuid)
 RETURNS TABLE(period_key text, period_end date)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  SELECT DISTINCT ON (w.period_label) w.period_label, w.period_end
    FROM public.financial_group_members m
    JOIN public.v_return_filing_workflow_state w ON w.entity_id = m.licensee_id
   WHERE m.group_id = _group_id
     AND w.status <> 'WITHDRAWN'
     AND w.period_label IS NOT NULL
   ORDER BY w.period_label, w.period_end DESC;
$function$
;
