-- Institution lists at production size (see 13). The institutions whose regulators, as
-- institution_regulator_ids finds them, include one of the given regulators: worked out together.
CREATE OR REPLACE FUNCTION public.institutions_of_regulators(_regs uuid[]) RETURNS uuid[]
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  WITH r AS (SELECT id FROM public.regulators WHERE id = ANY (_regs) AND lower(COALESCE(status, '')) = 'active'),
  lic AS MATERIALIZED (
    SELECT l.id FROM public.licenses l
     WHERE COALESCE(l.regulator_id, CASE WHEN l.regulator_id IS NULL THEN (public.application_responsibility_scope(l.application_id)).regulator_id END) = ANY (_regs)
  )
  SELECT COALESCE(array_agg(x.e), '{}') FROM (
    SELECT a.entity_id AS e FROM public.entity_supervision_assignments a WHERE a.regulator_id IN (SELECT id FROM r)
       AND lower(COALESCE(a.status, 'active')) IN ('active', 'current', 'primary')
       AND (a.effective_from IS NULL OR a.effective_from::date <= CURRENT_DATE) AND (a.effective_to IS NULL OR a.effective_to::date >= CURRENT_DATE)
    UNION SELECT l.id FROM public.licensees l JOIN public.sectors s ON s.id = l.sector_id WHERE s.regulator_id IN (SELECT id FROM r)
    UNION SELECT o.entity_id FROM public.entity_reporting_obligations o JOIN public.return_definitions d ON d.id = o.return_definition_id WHERE d.regulator_id IN (SELECT id FROM r)
    UNION SELECT el.entity_id FROM public.entity_licenses el WHERE el.license_id IN (SELECT id FROM lic)
    UNION SELECT l.id FROM public.licensees l WHERE l.license_id IN (SELECT id FROM lic)
  ) x WHERE x.e IS NOT NULL
$$;
REVOKE ALL ON FUNCTION public.institutions_of_regulators(uuid[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.institutions_of_regulators(uuid[]) TO service_role;

CREATE OR REPLACE FUNCTION public.licensee_readable_ids(_user uuid) RETURNS uuid[]
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE
  _lm jsonb; _li jsonb; _lm_view boolean; _li_view boolean; _external boolean; _open boolean; _regs uuid[]; _explicit boolean; _ids uuid[]; _inst uuid[];
BEGIN
  IF _user IS NULL THEN RETURN '{}'; END IF;
  IF public.is_super_admin(_user) OR public.has_permission(_user, 'licensee_management', 'view_all_entities')
     OR public.has_permission(_user, 'license_management', 'view_all_entities') THEN
    RETURN COALESCE((SELECT array_agg(id) FROM public.licensees), '{}');
  END IF;
  _external := public.has_external_role(_user);
  _li_view := public.has_permission(_user, 'licensee_management', 'view');
  _lm_view := public.has_permission(_user, 'license_management', 'view');
  _li := public.user_scope_for(_user, 'licensee_management', 'view');
  _lm := public.user_scope_for(_user, 'license_management', 'view');
  _open := public.institution_scope_open(_user, 'record');
  _explicit := (_li ->> 'scope') IN ('institution','assigned') OR (_lm ->> 'scope') IN ('institution','assigned');
  _regs := public.institution_staff_regulators(_user);
  _inst := CASE WHEN _external OR _open OR _explicit OR NOT (_li_view OR _lm_view) THEN '{}'::uuid[] ELSE public.institutions_of_regulators(_regs) END;
  SELECT COALESCE(array_agg(e.id), '{}') INTO _ids FROM public.licensees e
   WHERE (NOT _external AND (
            (_li_view AND CASE _li ->> 'scope' WHEN 'all' THEN true
               WHEN 'sector' THEN COALESCE(e.sector_id IS NOT NULL AND _li -> 'sectors' ? e.sector_id::text, false)
               WHEN 'institution' THEN COALESCE(_li -> 'licensees' ? e.id::text, false)
               WHEN 'assigned' THEN COALESCE(public.is_record_assigned_to_user(_user, 'licensee_management', e.id), false) ELSE false END)
            OR (_lm_view AND CASE _lm ->> 'scope' WHEN 'all' THEN true
               WHEN 'sector' THEN COALESCE(e.sector_id IS NOT NULL AND _lm -> 'sectors' ? e.sector_id::text, false)
               WHEN 'institution' THEN COALESCE(_lm -> 'licensees' ? e.id::text, false)
               WHEN 'assigned' THEN COALESCE(public.is_record_assigned_to_user(_user, 'license_management', e.id), false) ELSE false END))
          AND (_open OR _explicit
            OR e.id IN (SELECT unnest(_inst))
            OR EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id = _user AND m.entity_id = e.id
                        AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
            OR EXISTS (SELECT 1 FROM public.entity_user_access u WHERE u.user_id = _user AND u.entity_id = e.id
                        AND public.entity_link_current(u.is_active, u.start_date, u.end_date))))
      OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user AND p.licensee_id = e.id)
      OR EXISTS (SELECT 1 FROM public.ppoc_entity_mappings m WHERE m.ppoc_user_id = _user AND m.licensee_id = e.id AND m.is_active)
      OR _user IN (e.lead_regulator_id, e.regulator_officer_id, e.alternate_regulator_id, e.assigned_supervisor_id)
      OR (NOT _external AND EXISTS (SELECT 1 FROM public.entity_supervision_assignments a WHERE a.entity_id = e.id
            AND COALESCE(a.status,'active') = 'active' AND (a.effective_to IS NULL OR a.effective_to > now())
            AND _user IN (a.lead_supervisor_user_id, a.alternate_supervisor_user_id, a.supervisor_id)));
  RETURN _ids;
END $$;
