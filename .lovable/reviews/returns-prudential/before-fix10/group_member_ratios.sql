CREATE OR REPLACE FUNCTION public.group_member_ratios(_group_id uuid, _period_key text)
 RETURNS TABLE(licensee_id uuid, ratio_key text, label text, display_format text, value numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT DISTINCT ON (m.licensee_id, rm.code)
         m.licensee_id,
         rm.code AS ratio_key,
         rm.name AS label,
         CASE WHEN rm.unit = '%' THEN 'percent' ELSE 'number' END AS display_format,
         mv.value_numeric AS value
  FROM public.financial_group_members m
  JOIN public.return_filings rf ON rf.entity_id = m.licensee_id
  JOIN public.reporting_periods rp ON rp.id = rf.reporting_period_id
   AND rp.period_label = _period_key
  JOIN public.return_filing_versions rfv ON rfv.return_filing_id = rf.id
   AND rfv.status IN ('ACCEPTED', 'SUBMITTED', 'UNDER_REVIEW')
  JOIN public.return_metric_values mv ON mv.return_filing_version_id = rfv.id
   AND mv.source_kind = 'CALCULATED'
   AND COALESCE(mv.availability, 'AVAILABLE') = 'AVAILABLE'
   AND mv.value_numeric IS NOT NULL
  JOIN public.regulatory_metrics rm ON rm.id = mv.regulatory_metric_id
  WHERE m.group_id = _group_id
    AND m.consolidation_treatment <> 'excluded'
    AND (m.end_date IS NULL OR m.end_date >= CURRENT_DATE)
  ORDER BY m.licensee_id, rm.code,
           CASE WHEN rfv.status = 'ACCEPTED' THEN 0 ELSE 1 END,
           rfv.version_number DESC,
           COALESCE(mv.calculated_at, mv.recorded_at) DESC;
$function$
;
