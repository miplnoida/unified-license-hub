CREATE OR REPLACE FUNCTION public.entity_examination_released_reports()
 RETURNS TABLE(id uuid, examination_reference text, entity_id uuid, entity_name text, report_type text, title text, version integer, executive_summary text, content text, issued_at timestamp with time zone, response_due_date date)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  -- Reports formally released to the institution: the report issued for management response and the
  -- issued final report. The release boundary is the issue itself (status and issue date), never the
  -- report type, an approval or the examination stage. Report text only: no review trail, no recorded
  -- response, no file, no findings, workpapers or internal notes.
  SELECT r.id, e.reference, e.entity_id, l.name, r.report_type, r.title, r.version, r.executive_summary, r.content, r.issued_at, r.response_due_date
    FROM public.examination_reports r
    JOIN public.examinations e ON e.id = r.examination_id
    JOIN public.licensees l ON l.id = e.entity_id
   WHERE r.report_type IN ('draft', 'final') AND r.status = 'issued' AND r.issued_at IS NOT NULL
     AND auth.uid() IS NOT NULL
     AND public.examination_institution_user(auth.uid(), e.entity_id)
   ORDER BY r.issued_at DESC, r.report_type DESC, r.id;
$function$;
REVOKE ALL ON FUNCTION public.entity_examination_released_reports() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.entity_examination_released_reports() TO authenticated, service_role;

COMMENT ON FUNCTION public.entity_examination_reports() IS 'DEPRECATED: replaced by entity_examination_released_reports (also returns reports issued for management response)';