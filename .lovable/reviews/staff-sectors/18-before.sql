CREATE OR REPLACE FUNCTION public.license_scope_ids(_user uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 WITH regs AS (SELECT public.institution_staff_regulators(_user) r), mine AS (
   SELECT a.entity_id FROM public.entity_supervision_assignments a WHERE COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))
 SELECT COALESCE(array_agg(DISTINCT id),'{}'::uuid[]) FROM (
  SELECT l.id FROM public.licenses l LEFT JOIN public.applications ap ON ap.id=l.application_id LEFT JOIN public.sectors s ON s.id=l.sector_id, regs
   WHERE COALESCE(l.regulator_id,ap.regulator_id,CASE WHEN l.application_id IS NOT NULL THEN (public.application_responsibility_scope(l.application_id)).regulator_id END,s.regulator_id)=ANY(regs.r)
  UNION SELECT l.id FROM public.licenses l WHERE l.holder_id=_user
  UNION SELECT el.license_id FROM public.entity_licenses el WHERE el.entity_id IN (SELECT entity_id FROM mine)
  UNION SELECT e.license_id FROM public.licensees e WHERE e.id IN (SELECT entity_id FROM mine)
 ) z WHERE id IS NOT NULL $function$;

CREATE OR REPLACE FUNCTION public.license_case_in_scope(_user uuid, _license uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT _user IS NOT NULL AND _license IS NOT NULL AND (public.institution_scope_open(_user,'case')
  OR public.license_regulator_of(_license)=ANY(public.institution_staff_regulators(_user))
  OR EXISTS(SELECT 1 FROM public.licenses l WHERE l.id=_license AND l.holder_id=_user)
  OR EXISTS(SELECT 1 FROM public.entity_supervision_assignments a WHERE a.entity_id=public.entity_for_license(_license) AND COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))) $function$;

CREATE OR REPLACE FUNCTION public.can_read_license(_user uuid, _license_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  h_id uuid;
  s_id uuid;
  app_id uuid;
  lic_entity uuid;
BEGIN
  IF _user IS NULL OR _license_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;

  SELECT holder_id, sector_id, application_id
    INTO h_id, s_id, app_id
  FROM public.licenses WHERE id = _license_id;

  -- Supervisory / internal scoped access (unchanged)
  IF public.has_scoped_permission(_user, 'license_management', 'view', h_id, s_id, NULL)
     AND (public.institution_scope_open(_user,'record') OR public.license_case_in_scope(_user,_license_id)
          OR public.user_scope_for(_user,'license_management','view')->>'scope' IN ('institution','assigned')) THEN RETURN true; END IF;

  -- Holder side: the licence holder account itself
  IF h_id IS NOT NULL AND h_id = _user THEN RETURN true; END IF;

  -- Holder side: applicant on the originating application
  IF app_id IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.applications a
    WHERE a.id = app_id AND a.applicant_id = _user
  ) THEN RETURN true; END IF;

  -- Entity linked to this licence
  SELECT id INTO lic_entity FROM public.licensees WHERE id = public.entity_for_license(_license_id) LIMIT 1;

  IF lic_entity IS NOT NULL THEN
    IF public.can_read_licensee(_user, lic_entity) THEN RETURN true; END IF;
    IF EXISTS (
      SELECT 1 FROM public.entity_user_access ea
      WHERE (ea.user_id = _user
        AND ea.entity_id = lic_entity
        AND ea.is_active = true
        AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE)) AND public.entity_link_current(ea.is_active, ea.start_date, ea.end_date)
    ) THEN RETURN true; END IF;
  END IF;

  -- Legacy path: holder_id treated as a licensee id (older data)
  IF h_id IS NOT NULL AND public.can_read_licensee(_user, h_id) THEN RETURN true; END IF;

  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.license_read_all(_user uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  RETURN public.institution_scope_open(_user,'record') AND public.has_permission(_user, 'license_management', 'view')
     AND public.user_scope_for(_user, 'license_management', 'view') ->> 'scope' = 'all';
END;
$function$;

CREATE OR REPLACE FUNCTION public.license_register_page(_search text DEFAULT NULL::text, _status text DEFAULT NULL::text, _sector_id uuid DEFAULT NULL::uuid, _sla_state text DEFAULT NULL::text, _page integer DEFAULT 0, _page_size integer DEFAULT 25, _sort_by text DEFAULT 'valid_until'::text, _sort_dir text DEFAULT 'asc'::text)
 RETURNS TABLE(license_id uuid, license_number text, entity_id uuid, entity_name text, license_type text, status text, issued_at timestamp with time zone, valid_from timestamp with time zone, valid_until timestamp with time zone, sla_state text, days_to_expiry numeric, open_conditions integer, overdue_conditions integer, open_matter_kind text, next_action text, total_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_internal boolean; v_off int; v_open boolean; v_scope uuid[];
BEGIN
  v_internal := public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(),'license_management','view');
  v_open := public.institution_scope_open(auth.uid(),'record');
  v_scope := CASE WHEN v_open THEN '{}'::uuid[] ELSE public.license_scope_ids(auth.uid()) END;
  _page_size := LEAST(GREATEST(COALESCE(_page_size,25),1),200);
  v_off := GREATEST(COALESCE(_page,0),0) * _page_size;

  RETURN QUERY
  WITH base AS (
    SELECT l.*, le.id AS ent_id, le.name AS ent_name,
      CASE WHEN l.valid_until IS NULL THEN NULL ELSE EXTRACT(EPOCH FROM (l.valid_until - now()))/86400 END AS d2e,
      COALESCE((public.license_lifecycle_policy(l.sector_id,l.sub_sector_id,l.category_id)->>'renewal_window_days')::int, 90) AS win
    FROM public.licenses l
    LEFT JOIN public.licensees le ON le.id = public.entity_for_license(l.id)
    WHERE ((v_internal AND (v_open OR l.id = ANY(v_scope))) OR l.holder_id = auth.uid())
      AND (_status IS NULL OR l.status = _status)
      AND (_sector_id IS NULL OR l.sector_id = _sector_id)
      AND (_search IS NULL OR _search = '' OR l.license_number ILIKE '%'||_search||'%' OR COALESCE(le.name,'') ILIKE '%'||_search||'%' OR COALESCE(l.license_type,'') ILIKE '%'||_search||'%')
  ), scored AS (
    SELECT b.*,
      CASE WHEN b.status IN ('revoked','surrendered') THEN 'closed'
           WHEN b.d2e IS NULL THEN 'on_track'
           WHEN b.d2e < 0 THEN 'breached'
           WHEN b.d2e <= b.win THEN 'due_soon'
           ELSE 'on_track' END AS sla,
      (SELECT count(*)::int FROM public.license_conditions c WHERE c.license_id = b.id AND c.status IN ('open','in_progress')) AS oc,
      (SELECT count(*)::int FROM public.license_conditions c WHERE c.license_id = b.id AND c.status IN ('open','in_progress') AND c.due_date < current_date) AS ovc,
      (SELECT m.matter_kind FROM public.license_lifecycle_matters m WHERE m.license_id = b.id AND m.status = 'open' ORDER BY m.opened_at LIMIT 1) AS mk
    FROM base b
  ), filtered AS (
    SELECT * FROM scored WHERE (_sla_state IS NULL OR sla = _sla_state)
  )
  SELECT f.id, f.license_number, f.ent_id, COALESCE(f.ent_name, f.license_type),
         f.license_type, f.status, f.issued_at, f.valid_from, f.valid_until,
         f.sla, f.d2e, f.oc, f.ovc, f.mk,
         CASE
           WHEN f.status IN ('revoked','surrendered') THEN NULL
           WHEN f.mk IS NOT NULL THEN 'Progress ' || replace(f.mk,'_',' ')
           WHEN f.sla = 'breached' THEN 'Complete expiry review'
           WHEN f.sla = 'due_soon' THEN 'Start renewal'
           WHEN f.ovc > 0 THEN 'Review overdue conditions'
           ELSE NULL END,
         count(*) OVER ()
  FROM filtered f
  ORDER BY
    CASE WHEN _sort_dir = 'desc' THEN NULL ELSE
      CASE _sort_by WHEN 'license_number' THEN f.license_number WHEN 'status' THEN f.status ELSE NULL END END ASC,
    CASE WHEN _sort_dir = 'desc' THEN
      CASE _sort_by WHEN 'license_number' THEN f.license_number WHEN 'status' THEN f.status ELSE NULL END END DESC,
    CASE WHEN _sort_by = 'valid_until' AND _sort_dir <> 'desc' THEN f.valid_until END ASC NULLS LAST,
    CASE WHEN _sort_by = 'valid_until' AND _sort_dir = 'desc' THEN f.valid_until END DESC NULLS LAST,
    f.issued_at DESC
  LIMIT _page_size OFFSET v_off;
END $function$;

CREATE OR REPLACE FUNCTION public.can_read_license_appeal(_user_id uuid, _appeal_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.license_appeals la
    JOIN public.applications a ON a.id = la.application_id
    WHERE la.id = _appeal_id
      AND (
        la.filed_by = _user_id
        OR a.applicant_id = _user_id
        OR public.has_permission(_user_id, 'license_appeals', 'view')
        OR public.is_appeal_panel_member(_user_id, la.id)
      )
  );
$function$;
