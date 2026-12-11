CREATE OR REPLACE FUNCTION public.prudential_resolve_threshold(_metric_code text, _sector_id uuid, _as_of date)
 RETURNS TABLE(threshold_id uuid, label text, comparator text, warn_value numeric, breach_value numeric, unit text, threshold_version integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT t.id, t.label,
         COALESCE(tv.comparator, t.comparator),
         COALESCE(tv.warn_value, t.warn_value),
         COALESCE(tv.breach_value, t.breach_value),
         COALESCE(tv.unit, t.unit),
         COALESCE(tv.version, t.current_version, 1)
    FROM public.prudential_thresholds t
    LEFT JOIN public.prudential_threshold_versions tv
           ON tv.threshold_id = t.id
          AND (tv.effective_from IS NULL OR tv.effective_from <= _as_of)
          AND (tv.effective_to IS NULL OR tv.effective_to >= _as_of)
   WHERE t.is_active
     AND t.metric_key = _metric_code
     AND (t.sector_id IS NULL OR t.sector_id = _sector_id)
     AND (t.effective_from IS NULL OR t.effective_from <= _as_of)
     AND (t.effective_to IS NULL OR t.effective_to >= _as_of)
   ORDER BY (t.sector_id IS NULL), tv.effective_from DESC NULLS LAST, tv.version DESC NULLS LAST
   LIMIT 1;
$function$

