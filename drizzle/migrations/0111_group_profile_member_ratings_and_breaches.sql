-- Fix 10 follow-on: prudential_group_consolidated calls two routines that were never created,
-- so the group profile could not load. Both are read-only and internal.

-- Member ratings for the heatmap: the current prudential risk of record only (approved ratings),
-- and only for members whose risk of record the caller may read.
CREATE OR REPLACE FUNCTION public.group_member_camels(_group_id uuid)
RETURNS TABLE(licensee_id uuid, name text, ratings jsonb, overall_rating text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT m.licensee_id,
         l.name,
         CASE WHEN rr.id IS NOT NULL AND jsonb_typeof(rr.component_ratings) = 'array' THEN
           (SELECT COALESCE(jsonb_object_agg(lower(c->>'component_code'), c->>'rating'), '{}'::jsonb)
              FROM jsonb_array_elements(rr.component_ratings) c
             WHERE COALESCE(c->>'component_code', '') <> '' AND c->>'rating' IS NOT NULL)
         END AS ratings,
         rr.overall_rating
    FROM public.financial_group_members m
    JOIN public.licensees l ON l.id = m.licensee_id
    LEFT JOIN public.prudential_risk_of_record rr
      ON rr.entity_id = m.licensee_id AND rr.is_current
     AND public.prudential_risk_of_record_can_read(auth.uid(), m.licensee_id)
   WHERE m.group_id = _group_id;
$fn$;

-- Member breaches for the group period: current breaches of the members' filings whose reporting
-- period ends on the group period's end date, only for members the caller may view.
CREATE OR REPLACE FUNCTION public.group_member_breaches(_group_id uuid, _period_key text)
RETURNS TABLE(licensee_id uuid, entity_name text, metric_key text, label text, display_format text,
              value numeric, threshold_value numeric, comparator text, risk_level text, level text,
              period_label text, period_end date, detected_at timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $fn$
  SELECT m.licensee_id,
         l.name AS entity_name,
         b.metric_key,
         COALESCE(rm.name, b.metric_key) AS label,
         CASE WHEN rm.unit = '%' THEN 'percent' ELSE 'number' END AS display_format,
         b.value, b.threshold_value, b.comparator, b.risk_level, b.level,
         b.period_label, b.period_end, b.detected_at
    FROM public.financial_group_members m
    JOIN public.licensees l ON l.id = m.licensee_id
    JOIN public.v_prudential_current_breaches b ON b.entity_id = m.licensee_id
    LEFT JOIN public.regulatory_metrics rm ON rm.id = b.regulatory_metric_id
   WHERE m.group_id = _group_id
     AND b.period_end = public.group_period_end(_group_id, _period_key)
     AND public.can_read_prudential_entity(auth.uid(), m.licensee_id)
   ORDER BY l.name, b.metric_key;
$fn$;

REVOKE ALL ON FUNCTION public.group_member_camels(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.group_member_breaches(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.group_member_camels(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.group_member_breaches(uuid, text) TO service_role;