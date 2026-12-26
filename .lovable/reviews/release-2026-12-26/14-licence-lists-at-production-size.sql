-- Licence lists at production size (see 13). Same answers as entity_for_license,
-- license_regulator_of and license_within_responsibility, worked out for all licences together.
CREATE OR REPLACE FUNCTION public.license_entities() RETURNS TABLE(license_id uuid, ent uuid)
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  WITH linked AS (
    SELECT DISTINCT ON (el.license_id) el.license_id, el.entity_id
      FROM public.entity_licenses el JOIN public.licensees e ON e.id = el.entity_id
     ORDER BY el.license_id, (e.merged_into_entity_id IS NULL) DESC, COALESCE(el.is_primary, false) DESC, el.effective_from
  ), direct AS (
    SELECT DISTINCT ON (e.license_id) e.license_id, e.id FROM public.licensees e WHERE e.license_id IS NOT NULL ORDER BY e.license_id, e.created_at
  )
  SELECT l.id, CASE WHEN e.merged_into_entity_id IS NULL THEN e.id ELSE public.entity_follow_merge(e.id) END
    FROM public.licenses l LEFT JOIN linked k ON k.license_id = l.id LEFT JOIN direct d ON d.license_id = l.id
    LEFT JOIN public.licensees e ON e.id = COALESCE(k.entity_id, d.id)
$$;

-- Licences of the person's own regulators that their licensing responsibility covers.
CREATE OR REPLACE FUNCTION public.license_staff_ids(_user uuid) RETURNS uuid[]
    LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE regs uuid[]; narrowed boolean; fn uuid; by_entity boolean; by_sub boolean; ids uuid[];
BEGIN
  IF _user IS NULL THEN RETURN '{}'; END IF;
  regs := public.institution_staff_regulators(_user);
  IF cardinality(regs) = 0 THEN RETURN '{}'; END IF;
  narrowed := public.staff_licensing_narrowed(_user);
  fn := (SELECT id FROM public.regulatory_functions WHERE module_key = 'license_management' AND status = 'active');
  by_entity := narrowed AND EXISTS (SELECT 1 FROM public.staff_portfolios p JOIN public.staff_portfolio_scopes s ON s.portfolio_id = p.id WHERE p.user_id = _user AND s.scope_kind = 'entity');
  by_sub := narrowed AND EXISTS (SELECT 1 FROM public.staff_portfolios p JOIN public.staff_portfolio_scopes s ON s.portfolio_id = p.id WHERE p.user_id = _user AND s.scope_kind = 'sub_sector');
  WITH base AS MATERIALIZED (
    SELECT l.id, l.application_id, COALESCE(l.regulator_id, ap.regulator_id, CASE WHEN l.application_id IS NOT NULL THEN (public.application_responsibility_scope(l.application_id)).regulator_id END, s.regulator_id) AS reg,
           l.sector_id AS sec, l.sub_sector_id AS sub
      FROM public.licenses l LEFT JOIN public.applications ap ON ap.id = l.application_id LEFT JOIN public.sectors s ON s.id = l.sector_id
  ), b AS MATERIALIZED (SELECT * FROM base WHERE reg = ANY (regs))
  , full_scope AS MATERIALIZED (
    SELECT b.id, COALESCE(b.sec, a.sector_id, e.sector_id) AS sec, COALESCE(b.sub, a.sub_sector_id, e.sub_sector_id) AS sub, e.id AS ent
      FROM b LEFT JOIN LATERAL public.application_responsibility_scope(b.application_id) a ON true
      LEFT JOIN public.licensees e ON e.id = public.entity_for_license(b.id)
     WHERE narrowed AND (b.sec IS NULL OR by_entity OR (by_sub AND b.sub IS NULL))
  ), scope AS (
    SELECT b.id, b.reg, CASE WHEN f.id IS NULL THEN b.sec ELSE f.sec END AS sec,
           CASE WHEN by_sub THEN CASE WHEN f.id IS NULL THEN b.sub ELSE f.sub END END AS sub, CASE WHEN by_entity THEN f.ent END AS ent
      FROM b LEFT JOIN full_scope f ON f.id = b.id
  ), kinds AS MATERIALIZED (
    SELECT k.*, NOT narrowed OR COALESCE(public.staff_portfolio_allows(_user, k.reg, fn, k.sec, k.sub, k.ent), false) AS ok FROM (SELECT DISTINCT reg, sec, sub, ent FROM scope) k
  )
  SELECT COALESCE(array_agg(s.id), '{}') INTO ids FROM scope s
    JOIN kinds k ON k.reg = s.reg AND k.sec IS NOT DISTINCT FROM s.sec AND k.sub IS NOT DISTINCT FROM s.sub AND k.ent IS NOT DISTINCT FROM s.ent WHERE k.ok;
  RETURN ids;
END $$;
REVOKE ALL ON FUNCTION public.license_entities(), public.license_staff_ids(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.license_entities(), public.license_staff_ids(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.license_readable_ids(_user uuid) RETURNS uuid[]
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE
  _scope jsonb; _kind text; _view boolean; _open boolean; _case_open boolean; _regs uuid[]; _external boolean; _own_scope uuid[]; _ents uuid[]; _ids uuid[]; _staff uuid[];
BEGIN
  IF _user IS NULL THEN RETURN '{}'; END IF;
  IF public.is_super_admin(_user) THEN RETURN COALESCE((SELECT array_agg(id) FROM public.licenses), '{}'); END IF;
  _view := public.has_permission(_user, 'license_management', 'view');
  _scope := public.user_scope_for(_user, 'license_management', 'view');
  _kind := _scope ->> 'scope';
  _open := public.license_scope_open(_user, 'record');
  _case_open := public.license_scope_open(_user, 'case');
  _regs := public.institution_staff_regulators(_user);
  _external := public.has_external_role(_user);
  _own_scope := CASE WHEN _external AND _view THEN public.license_scope_ids(_user) ELSE '{}'::uuid[] END;
  _ents := public.licensee_readable_ids(_user);
  _staff := CASE WHEN _view AND NOT (_open OR _case_open) THEN public.license_staff_ids(_user) ELSE '{}'::uuid[] END;
  WITH l AS MATERIALIZED (
    SELECT l.id, l.holder_id, l.sector_id, l.application_id, e.ent FROM public.licenses l LEFT JOIN public.license_entities() e ON e.license_id = l.id
  )
  SELECT COALESCE(array_agg(l.id), '{}') INTO _ids FROM l
   WHERE l.holder_id = _user
      OR EXISTS (SELECT 1 FROM public.applications a WHERE a.id = l.application_id AND a.applicant_id = _user)
      OR l.ent = ANY (_ents) OR l.holder_id = ANY (_ents)
      OR EXISTS (SELECT 1 FROM public.entity_user_access ea WHERE ea.user_id = _user AND ea.entity_id = l.ent AND ea.is_active
                   AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE) AND public.entity_link_current(ea.is_active, ea.start_date, ea.end_date))
      OR (_view AND CASE _kind WHEN 'all' THEN true
             WHEN 'sector' THEN COALESCE(l.sector_id IS NOT NULL AND _scope -> 'sectors' ? l.sector_id::text, false)
             WHEN 'institution' THEN COALESCE(_scope -> 'licensees' ? l.holder_id::text, false)
             WHEN 'assigned' THEN COALESCE(l.holder_id IS NOT NULL AND public.is_record_assigned_to_user(_user, 'license_management', l.holder_id), false)
             ELSE false END
          AND (_open OR _case_open OR _kind IN ('institution','assigned')
               OR l.id = ANY (_own_scope)
               OR EXISTS (SELECT 1 FROM public.entity_supervision_assignments a WHERE a.entity_id = l.ent
                            AND COALESCE(a.status,'active') = 'active' AND (a.effective_to IS NULL OR a.effective_to > now())
                            AND _user IN (a.lead_supervisor_user_id, a.alternate_supervisor_user_id, a.supervisor_id))
               OR l.id = ANY (_staff)));
  RETURN _ids;
END $$;

CREATE OR REPLACE FUNCTION public.license_scope_ids(_user uuid) RETURNS uuid[]
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
 WITH mine AS (
   SELECT a.entity_id FROM public.entity_supervision_assignments a WHERE COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))
   , own AS (SELECT public.external_user_entity_ids(_user) entity_id UNION SELECT m.entity_id FROM public.entity_user_memberships m WHERE m.user_id=_user AND public.entity_membership_current(m.status,m.effective_from,m.effective_to))
 SELECT COALESCE(array_agg(DISTINCT id),'{}'::uuid[]) FROM (
  SELECT unnest(public.license_staff_ids(_user)) AS id
  UNION SELECT l.id FROM public.licenses l WHERE l.holder_id=_user
  UNION SELECT l.id FROM public.licenses l JOIN public.applications a ON a.id=l.application_id WHERE a.applicant_id=_user
  UNION SELECT public.ppoc_accessible_license_ids(_user)
  UNION SELECT x.id FROM own JOIN LATERAL (
     SELECT el.license_id id FROM public.entity_licenses el WHERE el.entity_id=own.entity_id UNION SELECT e.license_id FROM public.licensees e WHERE e.id=own.entity_id
     UNION SELECT l.id FROM public.licenses l JOIN public.applications a ON a.id=l.application_id WHERE a.entity_id=own.entity_id UNION SELECT l.id FROM public.licenses l WHERE l.holder_id=own.entity_id) x ON true
  UNION SELECT el.license_id FROM public.entity_licenses el WHERE el.entity_id IN (SELECT entity_id FROM mine)
  UNION SELECT e.license_id FROM public.licensees e WHERE e.id IN (SELECT entity_id FROM mine)
 ) z WHERE id IS NOT NULL $$;
