CREATE OR REPLACE FUNCTION public.returns_entity_calendar(_entity_id uuid)
 RETURNS TABLE(obligation_id uuid, period_id uuid, definition_code text, definition_name text, frequency text, period_label text, period_start date, period_end date, due_date date, period_status text, filing_id uuid, filing_reference text, filing_status text, current_version_id uuid, is_overdue boolean, days_remaining integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT o.id, p.id, d.code, d.name, o.frequency, p.period_label, p.period_start,
         p.period_end, p.due_date, p.status, f.id, f.filing_reference, f.status,
         (SELECT v.id FROM public.return_filing_versions v
           WHERE v.return_filing_id = f.id ORDER BY v.version_number DESC LIMIT 1),
         (p.due_date < CURRENT_DATE AND COALESCE(f.status,'DRAFT') NOT IN ('ACCEPTED','SUBMITTED','UNDER_REVIEW')),
         (p.due_date - CURRENT_DATE)
    FROM public.entity_reporting_obligations o
    JOIN public.reporting_periods p ON p.entity_reporting_obligation_id = o.id
    JOIN public.return_definitions d ON d.id = o.return_definition_id
    LEFT JOIN public.return_filings f ON f.reporting_period_id = p.id
   WHERE o.entity_id = _entity_id
     AND o.status = 'ACTIVE'
     AND (public.is_super_admin(auth.uid())
          OR (public.sec_is_internal_user(auth.uid())
              AND NOT public.has_external_role(auth.uid())
              AND public.has_permission(auth.uid(),'returns_management','view'))
          OR public.entity_membership_capability(auth.uid(), _entity_id, 'returns.view'))
   ORDER BY p.due_date DESC
   LIMIT 300;
$function$
;
