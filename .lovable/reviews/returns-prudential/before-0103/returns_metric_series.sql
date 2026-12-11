CREATE OR REPLACE FUNCTION public.returns_metric_series(_entity_id uuid, _metric_codes text[] DEFAULT NULL::text[], _limit integer DEFAULT 24)
 RETURNS TABLE(metric_code text, metric_name text, unit text, period_label text, period_end date, value_numeric numeric, availability text, source_kind text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT m.code, m.name, m.unit, p.period_label, p.period_end,
         mv.value_numeric, mv.availability, mv.source_kind
    FROM public.return_metric_values mv
    JOIN public.regulatory_metrics m ON m.id = mv.regulatory_metric_id
    JOIN public.reporting_periods p ON p.id = mv.reporting_period_id
    JOIN public.return_filing_versions v ON v.id = mv.return_filing_version_id
   WHERE mv.entity_id = _entity_id
     AND v.status IN ('SUBMITTED','UNDER_REVIEW','ACCEPTED','SUPERSEDED')
     AND (_metric_codes IS NULL OR m.code = ANY(_metric_codes))
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY m.code, p.period_end DESC
   LIMIT GREATEST(COALESCE(_limit, 24), 1) * 40;
$function$
;
