-- 1. Export log: a caller's own report is never proof of a completed export.
CREATE OR REPLACE FUNCTION public.request_export_job(_source text, _justification text, _from_date timestamp with time zone DEFAULT NULL::timestamp with time zone, _to_date timestamp with time zone DEFAULT NULL::timestamp with time zone, _module_filter text DEFAULT NULL::text, _export_format text DEFAULT 'csv'::text, _filters jsonb DEFAULT NULL::jsonb, _row_count integer DEFAULT NULL::integer, _file_path text DEFAULT NULL::text, _file_hash text DEFAULT NULL::text, _retention_days integer DEFAULT 90)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_id uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF _source IS NULL OR btrim(_source) = '' THEN
    RAISE EXCEPTION 'Export source is required';
  END IF;
  IF _justification IS NULL OR length(btrim(_justification)) < 10 THEN
    RAISE EXCEPTION 'A justification of at least 10 characters is required for regulated data exports';
  END IF;

  -- The row count, when given, is what the requester's screen reported. It is recorded as a
  -- report, never as a completed export; completion and the stored file are set only by the
  -- backend export service. A file location named by the caller is not recorded.
  INSERT INTO public.audit_export_jobs (
    requested_by, source, from_date, to_date, module_filter, status,
    row_count, file_path, file_hash, filters, export_format,
    justification, retention_expires_at, completed_at
  ) VALUES (
    v_uid, _source, _from_date, _to_date, _module_filter,
    CASE WHEN _row_count IS NULL THEN 'pending' ELSE 'reported' END,
    CASE WHEN _row_count IS NULL THEN NULL ELSE GREATEST(_row_count, 0) END,
    NULL, _file_hash, _filters, COALESCE(_export_format, 'csv'),
    btrim(_justification),
    now() + (GREATEST(1, LEAST(COALESCE(_retention_days, 90), 3650)) || ' days')::interval,
    NULL
  )
  RETURNING id INTO v_id;

  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.audit_export_jobs_guard_completion()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  -- Requests arriving with a user's or visitor's token can record an export but never mark it
  -- completed or attach a stored file; the backend export service (no user token) can.
  IF COALESCE(auth.role(), '') IN ('authenticated', 'anon') THEN
    IF TG_OP = 'INSERT' THEN
      IF NEW.status = 'completed' THEN
        NEW.status := 'reported';
      END IF;
      NEW.completed_at := NULL;
      NEW.file_path := NULL;
    ELSE
      IF NEW.status = 'completed' AND OLD.status IS DISTINCT FROM 'completed' THEN
        RAISE EXCEPTION 'Only the export service can mark an export completed';
      END IF;
      IF NEW.file_path IS DISTINCT FROM OLD.file_path
         OR NEW.completed_at IS DISTINCT FROM OLD.completed_at THEN
        RAISE EXCEPTION 'Only the export service can change an export''s file or completion time';
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_audit_export_jobs_guard_completion ON public.audit_export_jobs;
CREATE TRIGGER trg_audit_export_jobs_guard_completion
  BEFORE INSERT OR UPDATE ON public.audit_export_jobs
  FOR EACH ROW EXECUTE FUNCTION public.audit_export_jobs_guard_completion();

-- 2. Internal configuration is read by regulator staff only.
DROP POLICY IF EXISTS intake_rules_read_all ON public.complaint_intake_rules;
CREATE POLICY intake_rules_read_staff ON public.complaint_intake_rules
  FOR SELECT TO authenticated
  USING ((SELECT public.is_internal_staff((SELECT auth.uid()))));
REVOKE SELECT ON public.complaint_intake_rules FROM anon;

DROP POLICY IF EXISTS "Authenticated read holidays" ON public.business_calendar_holidays;
CREATE POLICY "Staff read holidays" ON public.business_calendar_holidays
  FOR SELECT TO authenticated
  USING ((SELECT public.is_internal_staff((SELECT auth.uid()))));

DROP POLICY IF EXISTS "Authenticated users can read sector alias map" ON public.sector_alias_map;
CREATE POLICY "Staff read sector alias map" ON public.sector_alias_map
  FOR SELECT TO authenticated
  USING ((SELECT public.is_internal_staff((SELECT auth.uid()))));

-- 3. The public states list offers active states only.
DROP POLICY IF EXISTS "Auth read states" ON public.states;
DROP POLICY IF EXISTS "Public read states" ON public.states;
CREATE POLICY "Public read active states" ON public.states
  FOR SELECT TO anon, authenticated
  USING (status = 'active');