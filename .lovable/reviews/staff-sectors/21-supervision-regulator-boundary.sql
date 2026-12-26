-- Supervision, conduct, inspection, enforcement and return case records follow the member of staff's authorised
-- regulators and current sector responsibilities. "All" on a role, or a "view all institutions" right inside one of
-- these areas, never crosses regulators. AML/CFT records keep today's rules unchanged.

-- Regulators a person is explicitly authorised for in an area of work: their own, a current responsibility, or a
-- regulator named on one of their roles.
CREATE FUNCTION public.module_staff_regulators(_user uuid,_modules text[]) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE(array_agg(DISTINCT x.r),'{}'::uuid[]) FROM (
  SELECT p.regulator_id r FROM public.profiles p WHERE p.id=_user AND p.regulator_id IS NOT NULL
  UNION SELECT sp.regulator_id FROM public.staff_portfolios sp LEFT JOIN public.regulatory_functions f ON f.id=sp.regulatory_function_id
   WHERE sp.user_id=_user AND sp.regulator_id IS NOT NULL AND sp.status='active' AND sp.effective_from<=now() AND (sp.effective_to IS NULL OR sp.effective_to>now())
     AND (sp.regulatory_function_id IS NULL OR f.module_key=ANY(_modules))
  UNION SELECT v.value_id FROM public.sec_user_roles ur JOIN public.sec_roles ro ON ro.id=ur.role_id AND COALESCE(ro.status,'active')='active'
    JOIN public.sec_role_scopes rs ON rs.role_id=ro.id JOIN public.sec_modules m ON m.id=rs.module_id JOIN public.sec_scope_types st ON st.id=rs.scope_type_id AND st.key='regulator'
    JOIN public.sec_role_scope_values v ON v.role_scope_id=rs.id AND v.value_id IS NOT NULL
   WHERE ur.user_id=_user AND COALESCE(ur.status,'active')='active' AND (ur.effective_from IS NULL OR ur.effective_from<=now()) AND (ur.effective_until IS NULL OR ur.effective_until>=now())
     AND (m.key=ANY(_modules) OR m.key='supervisory_spine')
 ) x $f$;

-- Institutions a person reaches in an area of work (one institution when _only is given). Where responsibilities are
-- recorded for the area they decide; otherwise the person's regulators do. Assignments and own membership always count.
CREATE FUNCTION public.module_entity_ids(_user uuid,_modules text[],_only uuid DEFAULT NULL) RETURNS uuid[]
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE regs uuid[]; fns uuid[]; narrowed boolean; ids uuid[];
BEGIN
 IF _user IS NULL THEN RETURN '{}'; END IF;
 SELECT COALESCE(array_agg(id),'{}') INTO fns FROM public.regulatory_functions WHERE module_key=ANY(_modules);
 narrowed:=EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=ANY(fns)) AND public.staff_portfolio_started(p));
 IF narrowed THEN
  SELECT COALESCE(array_agg(DISTINCT p.regulator_id),'{}') INTO regs FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now())
     AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=ANY(fns));
 ELSE regs:=public.module_staff_regulators(_user,_modules); END IF;
 SELECT COALESCE(array_agg(DISTINCT z.id),'{}') INTO ids FROM (
  SELECT e.id FROM (
    SELECT l.id,s.regulator_id r FROM public.licensees l JOIN public.sectors s ON s.id=l.sector_id WHERE (_only IS NULL OR l.id=_only)
    UNION SELECT a.entity_id,a.regulator_id FROM public.entity_supervision_assignments a WHERE (_only IS NULL OR a.entity_id=_only) AND lower(COALESCE(a.status,'active')) IN ('active','current','primary')
       AND (a.effective_from IS NULL OR a.effective_from::date<=CURRENT_DATE) AND (a.effective_to IS NULL OR a.effective_to::date>=CURRENT_DATE)
    UNION SELECT o.entity_id,d.regulator_id FROM public.entity_reporting_obligations o JOIN public.return_definitions d ON d.id=o.return_definition_id WHERE (_only IS NULL OR o.entity_id=_only)
    UNION SELECT x.entity_id,COALESCE(l.regulator_id,ap.regulator_id,CASE WHEN l.application_id IS NOT NULL THEN (public.application_responsibility_scope(l.application_id)).regulator_id END)
       FROM (SELECT el.entity_id,el.license_id FROM public.entity_licenses el UNION SELECT q.id,q.license_id FROM public.licensees q WHERE q.license_id IS NOT NULL) x
       JOIN public.licenses l ON l.id=x.license_id LEFT JOIN public.applications ap ON ap.id=l.application_id WHERE (_only IS NULL OR x.entity_id=_only)
   ) e JOIN public.licensees n ON n.id=e.id
   WHERE e.r=ANY(regs) AND (NOT narrowed OR EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.regulator_id=e.r AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now())
       AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=ANY(fns))
       AND (p.coverage_mode='all' OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id AND s.ended_at IS NULL AND COALESCE(s.effective_from,p.effective_from)<=now() AND (COALESCE(s.effective_to,p.effective_to) IS NULL OR COALESCE(s.effective_to,p.effective_to)>now())
             AND ((s.scope_kind='sector' AND s.sector_id=n.sector_id) OR (s.scope_kind='sub_sector' AND s.sub_sector_id=n.sub_sector_id) OR (s.scope_kind='entity' AND s.entity_id=n.id))))))
  UNION SELECT a.entity_id FROM public.entity_supervision_assignments a WHERE (_only IS NULL OR a.entity_id=_only) AND a.status='active' AND a.effective_from<=now() AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id) AND (a.regulatory_function_id IS NULL OR a.regulatory_function_id=ANY(fns))
  UNION SELECT l.id FROM public.licensees l WHERE (_only IS NULL OR l.id=_only) AND _user IN (l.lead_regulator_id,l.regulator_officer_id,l.alternate_regulator_id)
  UNION SELECT p.licensee_id FROM public.profiles p WHERE p.id=_user
  UNION SELECT m.licensee_id FROM public.ppoc_entity_mappings m WHERE m.ppoc_user_id=_user AND m.is_active
  UNION SELECT m.entity_id FROM public.entity_user_memberships m WHERE m.user_id=_user AND public.entity_membership_current(m.status,m.effective_from,m.effective_to)
  UNION SELECT u.entity_id FROM public.entity_user_access u WHERE u.user_id=_user AND public.entity_link_current(u.is_active,u.start_date,u.end_date)
 ) z WHERE z.id IS NOT NULL AND (_only IS NULL OR z.id=_only);
 RETURN ids;
END $f$;

-- True where this staff boundary does not apply: signed out, institution users and applicants (their own rules decide),
-- and a Super Administrator.
CREATE FUNCTION public.case_scope_open(_user uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT _user IS NULL OR public.is_super_admin(_user) OR NOT public.is_internal_staff(_user) $f$;

CREATE FUNCTION public.module_entity_in_scope(_user uuid,_entity uuid,_modules text[]) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT _user IS NOT NULL AND _entity IS NOT NULL AND (public.case_scope_open(_user) OR _entity=ANY(public.module_entity_ids(_user,_modules,_entity))) $f$;

-- Areas whose case records stop at the regulator. Configuration, settings, ownership registers and AML/CFT keep their own rules.
CREATE FUNCTION public.module_follows_regulator(_module text,_action text) RETURNS boolean
 LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $f$
 SELECT lower(COALESCE(_module,'')) IN ('market_conduct','market_conduct_investigation','inspection_management','prudential_supervision','enforcement_management','complaint_management','returns_management')
    AND lower(COALESCE(_action,''))<>'manage_config' $f$;

CREATE FUNCTION public.supervision_modules(_domain text) RETURNS text[]
 LANGUAGE sql IMMUTABLE SET search_path TO 'public' AS $f$
 SELECT CASE WHEN upper(COALESCE(_domain,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') THEN ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']
             ELSE ARRAY['prudential_supervision','inspection_management'] END $f$;

CREATE FUNCTION public.supervision_entity_in_scope(_user uuid,_entity uuid,_domain text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT upper(COALESCE(_domain,'PRUDENTIAL')) IN ('AML_CFT','AML') OR public.module_entity_in_scope(_user,_entity,public.supervision_modules(_domain)) $f$;

-- A plan, matter or intervention: the regulator recorded on it must be the person's, and one of its institutions (or,
-- without institutions, its sector) inside their responsibilities. An assigned supervisor of an institution keeps access.
CREATE FUNCTION public.supervision_record_in_scope(_user uuid,_entities uuid[],_regulator uuid,_sector uuid,_domain text) RETURNS boolean
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE mods text[]:=public.supervision_modules(_domain); reg uuid:=COALESCE(_regulator,CASE WHEN cardinality(COALESCE(_entities,'{}'))=0 THEN (SELECT s.regulator_id FROM public.sectors s WHERE s.id=_sector) END); fns uuid[];
BEGIN
 IF _user IS NULL THEN RETURN false; END IF;
 IF upper(COALESCE(_domain,'PRUDENTIAL')) IN ('AML_CFT','AML') OR public.case_scope_open(_user) THEN RETURN true; END IF;
 IF EXISTS(SELECT 1 FROM unnest(COALESCE(_entities,'{}'::uuid[])) e(id) WHERE public.user_has_entity_assignment(_user,e.id)) THEN RETURN true; END IF;
 IF cardinality(COALESCE(_entities,'{}'))>0 THEN
  RETURN (_regulator IS NULL OR _regulator=ANY(public.module_staff_regulators(_user,mods))) AND EXISTS(SELECT 1 FROM unnest(_entities) e(id) WHERE public.module_entity_in_scope(_user,e.id,mods));
 END IF;
 IF reg IS NULL OR NOT (reg=ANY(public.module_staff_regulators(_user,mods))) THEN RETURN false; END IF;
 SELECT COALESCE(array_agg(id),'{}') INTO fns FROM public.regulatory_functions WHERE module_key=ANY(mods);
 IF NOT EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=ANY(fns)) AND public.staff_portfolio_started(p)) THEN RETURN true; END IF;
 RETURN EXISTS(SELECT 1 FROM public.staff_portfolios p WHERE p.user_id=_user AND p.status='active' AND p.regulator_id=reg AND p.effective_from<=now() AND (p.effective_to IS NULL OR p.effective_to>now()) AND (p.regulatory_function_id IS NULL OR p.regulatory_function_id=ANY(fns))
   AND (p.coverage_mode='all' OR _sector IS NULL OR EXISTS(SELECT 1 FROM public.staff_portfolio_scopes s WHERE s.portfolio_id=p.id AND s.ended_at IS NULL AND COALESCE(s.effective_from,p.effective_from)<=now() AND (COALESCE(s.effective_to,p.effective_to) IS NULL OR COALESCE(s.effective_to,p.effective_to)>now()) AND s.scope_kind='sector' AND s.sector_id=_sector)));
END $f$;
REVOKE ALL ON FUNCTION public.module_staff_regulators(uuid,text[]),public.module_entity_ids(uuid,text[],uuid),public.case_scope_open(uuid),public.module_entity_in_scope(uuid,uuid,text[]),public.supervision_entity_in_scope(uuid,uuid,text),public.supervision_record_in_scope(uuid,uuid[],uuid,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.module_staff_regulators(uuid,text[]),public.module_entity_ids(uuid,text[],uuid),public.case_scope_open(uuid),public.module_entity_in_scope(uuid,uuid,text[]),public.supervision_entity_in_scope(uuid,uuid,text),public.supervision_record_in_scope(uuid,uuid[],uuid,uuid,text) TO anon,authenticated,service_role;


CREATE OR REPLACE FUNCTION public.can_read_inspection(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR (public.has_permission(_user_id, 'inspection_management', 'view_all_entities') AND (_entity_id IS NULL OR public.module_entity_in_scope(_user_id, _entity_id, ARRAY['inspection_management'])))
    OR (
      public.has_permission(_user_id, 'inspection_management', 'view')
      AND (_entity_id IS NULL
           OR public.user_has_entity_assignment(_user_id, _entity_id,
                public.regulatory_function_for_module('inspection_management')))
    );
$function$;

CREATE OR REPLACE FUNCTION public.can_read_enforcement(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR (public.has_permission(_user_id, 'enforcement_management', 'view_all_entities') AND (_entity_id IS NULL OR public.module_entity_in_scope(_user_id, _entity_id, ARRAY['enforcement_management'])))
    OR (
      public.has_permission(_user_id, 'enforcement_management', 'view')
      AND (
        _entity_id IS NULL
        OR public.user_has_entity_assignment(_user_id, _entity_id,
             public.regulatory_function_for_module('enforcement_management'))
        OR EXISTS (
          SELECT 1 FROM public.enforcement_actions ea
          WHERE ea.entity_id = _entity_id
            AND _user_id IN (ea.referred_by, ea.opened_by, ea.assigned_to)
        )
      )
    );
$function$;

CREATE OR REPLACE FUNCTION public.can_read_prudential_entity(_user uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user)
      OR (public.has_permission(_user,'prudential_supervision','view_all_entities') AND (_entity_id IS NULL OR public.module_entity_in_scope(_user,_entity_id,ARRAY['prudential_supervision'])))
      OR (
        public.has_permission(_user,'prudential_supervision','view')
        AND (
          _entity_id IS NULL
          OR public.user_has_entity_assignment(_user, _entity_id,
               public.regulatory_function_for_module('prudential_supervision'))
          OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                      WHERE (eua.entity_id=_entity_id AND eua.user_id=_user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
        )
      );
$function$;

CREATE OR REPLACE FUNCTION public.prudential_risk_of_record_can_read(_user uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user IS NOT NULL AND (
    public.is_super_admin(_user)
    OR (public.is_internal_staff(_user) AND (
          (public.has_permission(_user,'prudential_supervision','view_all_entities') AND (_entity_id IS NULL OR public.module_entity_in_scope(_user,_entity_id,ARRAY['prudential_supervision'])))
          OR (public.has_permission(_user,'prudential_supervision','view')
              AND public.user_has_entity_assignment(_user, _entity_id,
                    public.regulatory_function_for_module('prudential_supervision')))
       ))
  );
$function$;

CREATE OR REPLACE FUNCTION public.prudential_visible_entities(_user uuid)
 RETURNS TABLE(id uuid, name text, sector_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH flags AS (
    SELECT
      _user IS NOT NULL AND NOT public.has_external_role(_user) AS internal,
      _user IS NOT NULL AND (
        public.is_super_admin(_user)
      ) AS view_all,
      CASE WHEN _user IS NOT NULL AND public.has_permission(_user, 'prudential_supervision', 'view_all_entities')
           THEN public.module_entity_ids(_user, ARRAY['prudential_supervision']) END AS all_ids,
      _user IS NOT NULL AND public.has_permission(_user, 'prudential_supervision', 'view') AS can_view
  )
  SELECT l.id, l.name, l.sector_id
    FROM public.licensees l, flags f
   WHERE f.internal
     AND (
       f.view_all
       OR l.id = ANY (f.all_ids)
       OR (
         f.can_view
         AND (
           l.lead_regulator_id = _user
           OR l.regulator_officer_id = _user
           OR l.alternate_regulator_id = _user
           OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                       WHERE (eua.entity_id = l.id AND eua.user_id = _user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
         )
       )
     );
$function$;

CREATE OR REPLACE FUNCTION public.prudential_dashboard_metrics()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
BEGIN
  IF _uid IS NULL OR public.has_external_role(_uid) OR NOT (public.is_super_admin(_uid)
       OR public.has_permission(_uid, 'prudential_supervision', 'view')
       OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')) THEN
    RAISE EXCEPTION 'permission denied: prudential_supervision.view' USING ERRCODE = '42501';
  END IF;
  RETURN (
    WITH scope AS MATERIALIZED (
      SELECT l.id FROM public.licensees l
       WHERE CASE WHEN public.is_super_admin(_uid) THEN true
                  WHEN public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')
                    THEN l.id = ANY ((SELECT public.module_entity_ids(_uid, ARRAY['prudential_supervision']))::uuid[])
                  ELSE public.can_read_prudential_entity(_uid, l.id) END
    )
    SELECT jsonb_build_object(
      'total_entities', (SELECT count(*) FROM scope),
      'open_actions', (SELECT count(*) FROM public.prudential_actions a WHERE a.status IN ('open','in_progress') AND a.entity_id IN (SELECT id FROM scope)),
      'overdue_actions', (SELECT count(*) FROM public.prudential_actions a WHERE a.status = 'overdue' AND a.entity_id IN (SELECT id FROM scope)),
      'recent_breaches', (SELECT count(*) FROM public.return_threshold_breaches b WHERE b.detected_at > now() - interval '30 days' AND b.entity_id IN (SELECT id FROM scope)),
      'stress_events_30d', (SELECT count(*) FROM public.prudential_stress_events e WHERE e.triggered_at > now() - interval '30 days' AND e.entity_id IN (SELECT id FROM scope)),
      'open_escalations', (SELECT count(*) FROM public.prudential_escalations e WHERE e.status IN ('open','under_review') AND e.entity_id IN (SELECT id FROM scope)),
      'assessments_draft', (SELECT count(*) FROM public.prudential_assessments p WHERE p.status = 'draft' AND p.entity_id IN (SELECT id FROM scope)),
      'assessments_approved_30d', (SELECT count(*) FROM public.prudential_assessments p WHERE p.status = 'approved' AND p.approved_at > now() - interval '30 days' AND p.entity_id IN (SELECT id FROM scope))
    )
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_read_financial_group(_user uuid, _group_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_user)
      OR (public.has_permission(_user, 'prudential_supervision', 'view_all_entities')
          AND NOT EXISTS (SELECT 1 FROM public.financial_group_members x WHERE x.group_id = _group_id)
          AND NOT EXISTS (SELECT 1 FROM public.financial_groups h WHERE h.id = _group_id AND h.holding_entity_id IS NOT NULL))
      OR EXISTS (
           SELECT 1 FROM public.financial_group_members m
           WHERE m.group_id = _group_id
             AND public.can_read_prudential_entity(_user, m.licensee_id)
         )
      OR EXISTS (
           SELECT 1 FROM public.financial_groups g
           WHERE g.id = _group_id AND g.holding_entity_id IS NOT NULL
             AND public.can_read_prudential_entity(_user, g.holding_entity_id)
         );
$function$;

CREATE OR REPLACE FUNCTION public.can_read_return_filed_row(_user_id uuid, _entity_id uuid, _on_behalf_of_licensee_id uuid, _created_by uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE s_id uuid; lic uuid := COALESCE(_entity_id, _on_behalf_of_licensee_id);
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'view_all_entities') AND (lic IS NULL OR public.module_entity_in_scope(_user_id,lic,ARRAY['returns_management'])) THEN RETURN true; END IF;
  IF _created_by = _user_id THEN RETURN true; END IF;
  IF lic IS NOT NULL THEN
    SELECT sector_id INTO s_id FROM public.licensees WHERE id = lic;
    IF public.has_scoped_permission(_user_id, 'returns_management', 'view', lic, s_id, _created_by) AND public.module_entity_in_scope(_user_id,lic,ARRAY['returns_management']) THEN RETURN true; END IF;
  END IF;
  IF public.user_has_entity_assignment(_user_id, _entity_id)
     OR public.user_has_entity_assignment(_user_id, _on_behalf_of_licensee_id) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id AND p.licensee_id IS NOT NULL
             AND (p.licensee_id = _entity_id OR p.licensee_id = _on_behalf_of_licensee_id)) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.entity_user_access eua
             WHERE (eua.user_id = _user_id AND eua.is_active = true
               AND (eua.end_date IS NULL OR eua.end_date > now())
               AND eua.entity_id = ANY (ARRAY[_entity_id, _on_behalf_of_licensee_id])) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.ppoc_mapped_licensee_ids(_user_id) AS m(licensee_id)
             WHERE m.licensee_id = _entity_id OR m.licensee_id = _on_behalf_of_licensee_id) THEN RETURN true; END IF;
  IF _return_id IS NOT NULL AND (
       public.external_can_access_return_filed(_user_id, _return_id, 'can_view_status')
    OR public.external_can_access_return_filed(_user_id, _return_id, 'can_submit_returns')
  ) THEN RETURN true; END IF;
  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_read_return_filed(_user_id uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.returns_filed%ROWTYPE;
BEGIN
  IF _user_id IS NULL OR _return_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  SELECT * INTO r FROM public.returns_filed WHERE id = _return_id;
  IF NOT FOUND THEN RETURN false; END IF;
  RETURN public.can_read_return_filed_row(_user_id, r.entity_id, r.on_behalf_of_licensee_id, r.created_by, r.id);
END $function$;

CREATE OR REPLACE FUNCTION public.can_view_entity_returns(_user_id uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR (public.has_permission(_user_id, 'returns_management', 'view_all_entities') AND public.module_entity_in_scope(_user_id,_licensee_id,ARRAY['returns_management']))
    OR public.user_has_entity_assignment(_user_id, _licensee_id,
         public.regulatory_function_for_module('returns_management'));
$function$;

CREATE OR REPLACE FUNCTION public.can_view_entity_returns(_user_id uuid, _licensee_id uuid, _workflow_status text, _status text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user_id IS NULL OR _licensee_id IS NULL THEN false
    WHEN public.is_super_admin(_user_id) THEN true
    WHEN (public.has_permission(_user_id, 'returns_management', 'view_all_entities') AND public.module_entity_in_scope(_user_id,_licensee_id,ARRAY['returns_management'])) THEN true
    WHEN public.has_permission(_user_id, 'returns_management', 'view')
      AND public.user_has_entity_assignment(_user_id, _licensee_id,
            public.regulatory_function_for_module('returns_management')) THEN true
    WHEN public.user_has_entity_assignment(_user_id, _licensee_id,
            public.regulatory_function_for_module('returns_management'))
      AND public.is_assignment_only_regulator(_user_id)
      AND public.return_status_is_submitted_lifecycle(
        COALESCE(NULLIF(_workflow_status, ''), _status)
      ) THEN true
    ELSE false
  END;
$function$;

CREATE OR REPLACE FUNCTION public.can_read_examination_in_domain(_user_id uuid, _entity_id uuid, _domain_code text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.can_read_examination(_user_id, _entity_id)
     AND (_entity_id IS NULL OR public.supervision_entity_in_scope(_user_id, _entity_id, _domain_code))
     AND (
       public.is_super_admin(_user_id)
       OR CASE upper(coalesce(_domain_code, 'PRUDENTIAL'))
            WHEN 'AML_CFT' THEN public.has_permission(_user_id, 'aml_supervision', 'view')
            WHEN 'CONDUCT' THEN public.has_permission(_user_id, 'market_conduct', 'view')
            ELSE public.has_permission(_user_id, 'prudential_supervision', 'view')
              OR public.has_permission(_user_id, 'inspection_management', 'view')
          END
     );
$function$;

CREATE OR REPLACE FUNCTION public.examination_child_read_allowed(_uid uuid, _examination_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT (NOT public.examination_is_prudential(_examination_id)
          AND EXISTS (SELECT 1 FROM public.examinations x WHERE x.id = _examination_id AND public.supervision_entity_in_scope(_uid, x.entity_id, x.domain_code)))
      OR NOT public.is_internal_staff(_uid)
      OR public.is_super_admin(_uid)
      OR EXISTS (SELECT 1 FROM public.examinations e
                  WHERE e.id = _examination_id
                    AND public.can_read_examination_in_domain(_uid, e.entity_id, e.domain_code));
$function$;

CREATE OR REPLACE FUNCTION public.examination_child_write_allowed(_uid uuid, _examination_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT (NOT public.examination_is_prudential(_examination_id)
          AND EXISTS (SELECT 1 FROM public.examinations x WHERE x.id = _examination_id AND public.supervision_entity_in_scope(_uid, x.entity_id, x.domain_code)))
      OR (NOT EXISTS (SELECT 1 FROM public.examinations x WHERE x.id = _examination_id AND x.stage IN ('closed','cancelled'))
          AND (public.is_super_admin(_uid)
               OR ((public.examination_action_allowed(_uid, _examination_id, 'edit', false)
                    OR public.examination_action_allowed(_uid, _examination_id, 'workflow_action', false))
                   AND EXISTS (SELECT 1 FROM public.examinations e
                                WHERE e.id = _examination_id
                                  AND public.can_read_examination_in_domain(_uid, e.entity_id, e.domain_code)
                                  AND public.supervisory_entity_scope_permits(_uid, e.entity_id)))));
$function$;

CREATE OR REPLACE FUNCTION public.can_read_examination_linked_action(_user uuid, _source_type text, _source_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _source_type = 'examination_finding'
     AND EXISTS (
       SELECT 1
       FROM public.examination_findings f
       JOIN public.examinations e ON e.id = f.examination_id
       WHERE f.id = _source_id
         AND public.can_read_examination(_user, e.entity_id) AND public.supervision_entity_in_scope(_user, e.entity_id, e.domain_code)
     );
$function$;

CREATE OR REPLACE FUNCTION public.supervisory_finding_entity_scope_allows(_uid uuid, _entity_id uuid, _domain_code text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT upper(coalesce(_domain_code, 'PRUDENTIAL')) IN ('AML_CFT','AML')
      OR (upper(coalesce(_domain_code, 'PRUDENTIAL')) IN ('MARKET_CONDUCT','CONDUCT') AND public.supervision_entity_in_scope(_uid, _entity_id, _domain_code))
      OR public.is_super_admin(_uid)
      OR NOT public.is_internal_staff(_uid)
      OR (public.can_read_examination(_uid, _entity_id) AND public.supervision_entity_in_scope(_uid, _entity_id, _domain_code));
$function$;

CREATE OR REPLACE FUNCTION public.supervisory_plan_scope_permits(_uid uuid, _entity_ids uuid[], _regulator_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.is_super_admin(_uid)
      OR ((public.has_permission(_uid, 'supervisory_spine', 'view_all_entities')
           OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities'))
          AND public.supervision_record_in_scope(_uid, _entity_ids, _regulator_id, NULL, 'PRUDENTIAL'))
      OR (COALESCE(cardinality(_entity_ids), 0) = 0
          AND (_regulator_id IS NULL OR _regulator_id = ANY (public.sec_user_regulators(_uid))))
      OR EXISTS (SELECT 1 FROM unnest(COALESCE(_entity_ids, '{}'::uuid[])) e(id)
                  WHERE public.user_has_entity_assignment(_uid, e.id));
$function$;

CREATE OR REPLACE FUNCTION public.e360_section_in_scope(_user uuid, _entity uuid, _section text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 SELECT public.e360_section_allowed(_user,_section) AND (_section LIKE 'aml%' OR CASE
   WHEN _section IN ('overview','identity','business_profile','licences','ownership','relationships','governance','timeline','provenance') THEN public.institution_in_scope(_user,_entity,'record')
   ELSE public.institution_in_scope(_user,_entity,'case') OR public.module_entity_in_scope(_user,_entity,ARRAY[CASE
      WHEN _section LIKE 'fit_and_proper%' THEN 'fit_and_proper' WHEN _section IN ('prudential','risk','supervision') THEN 'prudential_supervision'
      WHEN _section='returns' THEN 'returns_management' WHEN _section='examinations' THEN 'inspection_management'
      WHEN _section='enforcement' THEN 'enforcement_management' WHEN _section='market_conduct' THEN 'market_conduct' ELSE 'none' END]) END) $function$;

-- AML/CFT examinations keep the earlier rule (certification freeze).
CREATE OR REPLACE FUNCTION public.regulatory_scope_allows_unbounded(_user_id uuid, _module text, _action text, _regulator_id uuid, _sector_id uuid, _sub_sector_id uuid, _entity_id uuid, _owner_id uuid, _function_override uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  g jsonb; fn uuid; scope jsonb;
  e_sector uuid; e_sub uuid; e_reg uuid;
  role_ok boolean := false;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;

  -- 1. canonical RBAC permission
  IF NOT public.has_permission(_user_id, _module, _action) THEN RETURN false; END IF;

  -- the narrowing layers are evaluated against the TARGET regulatory function
  fn := COALESCE(_function_override, public.regulatory_function_for_module(_module));

  -- 2. record scope derived server-side; fail closed on conflict
  IF _entity_id IS NOT NULL THEN
    scope := public.entity_regulatory_scope(_entity_id);
    IF scope IS NULL THEN RETURN false; END IF;
    e_sector := NULLIF(scope ->> 'sector_id','')::uuid;
    e_sub := NULLIF(scope ->> 'sub_sector_id','')::uuid;
    e_reg := NULLIF(scope ->> 'regulator_id','')::uuid;

    IF _sector_id IS NOT NULL AND e_sector IS NOT NULL AND _sector_id <> e_sector THEN RETURN false; END IF;
    IF _sub_sector_id IS NOT NULL AND e_sub IS NOT NULL AND _sub_sector_id <> e_sub THEN RETURN false; END IF;
    IF _regulator_id IS NOT NULL AND e_reg IS NOT NULL AND _regulator_id <> e_reg THEN RETURN false; END IF;

    _sector_id := COALESCE(e_sector, _sector_id);
    _sub_sector_id := COALESCE(e_sub, _sub_sector_id);
    _regulator_id := COALESCE(e_reg, _regulator_id);
  END IF;

  IF _sector_id IS NULL AND _sub_sector_id IS NOT NULL THEN
    SELECT ss.sector_id INTO _sector_id FROM public.sub_sectors ss WHERE ss.id = _sub_sector_id;
  END IF;
  IF _regulator_id IS NULL AND _sector_id IS NOT NULL THEN
    SELECT s.regulator_id INTO _regulator_id FROM public.sectors s WHERE s.id = _sector_id;
  END IF;

  -- 3. role grant scope (independent grants)
  g := public.user_scope_grants_for(_user_id, _module, _action);
  IF NOT COALESCE((g ->> 'qualified')::boolean, false) THEN RETURN false; END IF;

  role_ok :=
    COALESCE((g ->> 'all')::boolean, false)
    OR (_regulator_id IS NOT NULL AND (g -> 'regulators') @> to_jsonb(_regulator_id))
    OR (_sector_id IS NOT NULL AND (g -> 'sectors') @> to_jsonb(_sector_id))
    OR (_sub_sector_id IS NOT NULL AND (g -> 'sub_sectors') @> to_jsonb(_sub_sector_id))
    OR (_entity_id IS NOT NULL AND (g -> 'institutions') @> to_jsonb(_entity_id))
    OR (COALESCE((g ->> 'own')::boolean, false) AND _owner_id IS NOT NULL AND _owner_id = _user_id)
    OR (COALESCE((g ->> 'assigned')::boolean, false) AND _entity_id IS NOT NULL
        AND public.user_has_entity_assignment(_user_id, _entity_id, fn))
    OR (COALESCE((g ->> 'team')::boolean, false) AND _entity_id IS NOT NULL
        AND public.user_team_covers_entity(_user_id, _entity_id, fn));

  IF NOT role_ok THEN RETURN false; END IF;

  -- 4. portfolio narrowing (target-function aware)
  IF NOT public.staff_portfolio_allows(_user_id, _regulator_id, fn,
        _sector_id, _sub_sector_id, _entity_id) THEN
    RETURN false;
  END IF;

  -- 5. mandate narrowing for regulator + TARGET function
  IF NOT public.regulator_mandate_supports(_regulator_id, fn, _sector_id, _sub_sector_id) THEN
    RETURN false;
  END IF;

  RETURN true;
END;
$function$;
REVOKE ALL ON FUNCTION public.regulatory_scope_allows_unbounded(uuid,text,text,uuid,uuid,uuid,uuid,uuid,uuid) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.examination_action_allowed(_user_id uuid, _examination_id uuid, _action text, _require_case_team boolean DEFAULT true)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_entity uuid; v_aml boolean;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF NOT public.can_act_on_examination(_user_id, _action) THEN RETURN false; END IF;

  SELECT entity_id, upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') INTO v_entity, v_aml FROM public.examinations WHERE id=_examination_id;
  IF v_entity IS NOT NULL
     AND NOT (CASE WHEN v_aml
           THEN public.regulatory_scope_allows_unbounded(_user_id,'inspection_management',_action,NULL,NULL,NULL,v_entity,NULL,NULL)
           ELSE public.regulatory_scope_allows(_user_id,'inspection_management',_action,NULL,NULL,NULL,v_entity,NULL) END) THEN
    RETURN false;
  END IF;

  IF _require_case_team
     AND public.examination_case_team_role(_user_id,_examination_id) IS NULL THEN
    RETURN false;
  END IF;
  RETURN true;
END; $function$;

CREATE OR REPLACE FUNCTION public.supervisory_intervention_execution_capabilities(_intervention_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid();
        _iv public.supervisory_intervention;
        _c jsonb; _kind text; _allowed text[];
        _activity_id uuid; _activity_kind text; _activity_route text;
        _can boolean := false; _block text;
        _status text;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO _iv FROM public.supervisory_intervention WHERE id = _intervention_id;
  IF _iv.id IS NULL THEN
    RAISE EXCEPTION 'not_found: intervention' USING ERRCODE = '22023';
  END IF;
  IF NOT public.supervision_record_in_scope(_uid, CASE WHEN _iv.licensee_id IS NULL THEN '{}'::uuid[] ELSE ARRAY[_iv.licensee_id] END, _iv.regulator_id, _iv.sector_id, _iv.domain_code) THEN
    RAISE EXCEPTION 'not_found: intervention' USING ERRCODE = '22023';
  END IF;
  IF _iv.licensee_id IS NOT NULL THEN
    PERFORM public.supervisory_entity_scope_check(_uid, _iv.licensee_id);
  END IF;

  _c := public.supervisory_intervention_execution_contract(_iv.intervention_type);
  _kind := _c->>'execution_kind';
  SELECT array_agg(x) INTO _allowed
    FROM jsonb_array_elements_text(_c->'allowed_engagement_types') AS t(x);
  _allowed := coalesce(_allowed, ARRAY[]::text[]);
  _status := upper(coalesce(_iv.status, ''));

  IF _iv.examination_id IS NOT NULL THEN
    _activity_id := _iv.examination_id; _activity_kind := 'EXAMINATION';
    _activity_route := '/supervision/examinations/' || _iv.examination_id::text;
  ELSIF _iv.investigation_id IS NOT NULL THEN
    _activity_id := _iv.investigation_id; _activity_kind := 'INVESTIGATION';
  ELSIF _iv.thematic_review_id IS NOT NULL THEN
    _activity_id := _iv.thematic_review_id; _activity_kind := 'THEMATIC_REVIEW';
  END IF;

  IF _kind <> 'EXAMINATION' THEN
    _block := CASE _kind
      WHEN 'LIGHTWEIGHT' THEN 'This intervention is a lightweight supervisory action, not a formal examination. Complete or decide it, request information, or escalate it to a formal offsite review or examination.'
      WHEN 'INVESTIGATION' THEN 'This intervention is executed as an investigation, not an examination.'
      WHEN 'REFERRAL' THEN 'This intervention is a referral and has no examination execution.'
      ELSE 'This intervention type has no recognised execution object.'
    END;
  ELSIF _activity_id IS NOT NULL THEN
    _block := 'A supervisory activity has already been opened for this intervention.';
  ELSIF _status NOT IN ('ENDORSED','ACTIVE') THEN
    _block := 'The intervention must be endorsed before an examination is opened (current ' || _status || ').';
  ELSE
    _can := true;
  END IF;

  RETURN jsonb_build_object(
    'intervention_id', _iv.id,
    'intervention_type', _iv.intervention_type,
    'status', _iv.status,
    'domain_code', _iv.domain_code,
    'execution_kind', _kind,
    'can_open_examination', _can,
    'allowed_engagement_types', to_jsonb(_allowed),
    'default_engagement_type', _c->>'default_engagement_type',
    'requires_explicit_engagement', (_c->>'requires_explicit_engagement')::boolean,
    'block_reason', _block,
    'existing_activity_id', _activity_id,
    'existing_activity_kind', _activity_kind,
    'existing_activity_route', _activity_route,
    'engagement_vocabulary', public.supervisory_engagement_types()
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.supervisory_plan_eligible_officers(_entity_id uuid)
 RETURNS TABLE(user_id uuid, full_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT p.id, COALESCE(p.full_name, p.email)
    FROM public.profiles p
   WHERE public.supervisory_entity_scope_permits(auth.uid(), _entity_id)
     AND (_entity_id IS NULL OR public.supervision_entity_in_scope(auth.uid(), _entity_id, 'PRUDENTIAL'))
     AND public.has_any_permission(auth.uid(), ARRAY['supervisory_spine.view','prudential_supervision.view'])
     AND NOT public.is_super_admin(p.id)
     AND public.supervisory_plan_officer_eligible(p.id, _entity_id)
   ORDER BY 2;
$function$;

CREATE OR REPLACE FUNCTION public.regulatory_scope_allows(_user_id uuid, _module text, _action text, _regulator_id uuid, _sector_id uuid, _sub_sector_id uuid, _entity_id uuid, _owner_id uuid, _function_override uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  g jsonb; fn uuid; scope jsonb;
  e_sector uuid; e_sub uuid; e_reg uuid;
  role_ok boolean := false;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;

  -- 1. canonical RBAC permission
  IF NOT public.has_permission(_user_id, _module, _action) THEN RETURN false; END IF;

  -- the narrowing layers are evaluated against the TARGET regulatory function
  fn := COALESCE(_function_override, public.regulatory_function_for_module(_module));

  -- 2. record scope derived server-side; fail closed on conflict
  IF _entity_id IS NOT NULL THEN
    scope := public.entity_regulatory_scope(_entity_id);
    IF scope IS NULL THEN RETURN false; END IF;
    e_sector := NULLIF(scope ->> 'sector_id','')::uuid;
    e_sub := NULLIF(scope ->> 'sub_sector_id','')::uuid;
    e_reg := NULLIF(scope ->> 'regulator_id','')::uuid;

    IF _sector_id IS NOT NULL AND e_sector IS NOT NULL AND _sector_id <> e_sector THEN RETURN false; END IF;
    IF _sub_sector_id IS NOT NULL AND e_sub IS NOT NULL AND _sub_sector_id <> e_sub THEN RETURN false; END IF;
    IF _regulator_id IS NOT NULL AND e_reg IS NOT NULL AND _regulator_id <> e_reg THEN RETURN false; END IF;

    _sector_id := COALESCE(e_sector, _sector_id);
    _sub_sector_id := COALESCE(e_sub, _sub_sector_id);
    _regulator_id := COALESCE(e_reg, _regulator_id);
  END IF;

  IF _sector_id IS NULL AND _sub_sector_id IS NOT NULL THEN
    SELECT ss.sector_id INTO _sector_id FROM public.sub_sectors ss WHERE ss.id = _sub_sector_id;
  END IF;
  IF _regulator_id IS NULL AND _sector_id IS NOT NULL THEN
    SELECT s.regulator_id INTO _regulator_id FROM public.sectors s WHERE s.id = _sector_id;
  END IF;

  -- 3. role grant scope (independent grants)
  g := public.user_scope_grants_for(_user_id, _module, _action);
  IF NOT COALESCE((g ->> 'qualified')::boolean, false) THEN RETURN false; END IF;

  role_ok :=
    (COALESCE((g ->> 'all')::boolean, false)
      AND (NOT public.module_follows_regulator(_module, _action)
           OR (_regulator_id IS NULL AND _entity_id IS NULL)
           OR (_entity_id IS NOT NULL AND public.module_entity_in_scope(_user_id, _entity_id, ARRAY[lower(_module)]))
           OR (_entity_id IS NULL AND _regulator_id = ANY (public.module_staff_regulators(_user_id, ARRAY[lower(_module)])))))
    OR (_regulator_id IS NOT NULL AND (g -> 'regulators') @> to_jsonb(_regulator_id))
    OR (_sector_id IS NOT NULL AND (g -> 'sectors') @> to_jsonb(_sector_id))
    OR (_sub_sector_id IS NOT NULL AND (g -> 'sub_sectors') @> to_jsonb(_sub_sector_id))
    OR (_entity_id IS NOT NULL AND (g -> 'institutions') @> to_jsonb(_entity_id))
    OR (COALESCE((g ->> 'own')::boolean, false) AND _owner_id IS NOT NULL AND _owner_id = _user_id)
    OR (COALESCE((g ->> 'assigned')::boolean, false) AND _entity_id IS NOT NULL
        AND public.user_has_entity_assignment(_user_id, _entity_id, fn))
    OR (COALESCE((g ->> 'team')::boolean, false) AND _entity_id IS NOT NULL
        AND public.user_team_covers_entity(_user_id, _entity_id, fn));

  IF NOT role_ok THEN RETURN false; END IF;

  -- 4. portfolio narrowing (target-function aware)
  IF NOT public.staff_portfolio_allows(_user_id, _regulator_id, fn,
        _sector_id, _sub_sector_id, _entity_id) THEN
    RETURN false;
  END IF;

  -- 5. mandate narrowing for regulator + TARGET function
  IF NOT public.regulator_mandate_supports(_regulator_id, fn, _sector_id, _sub_sector_id) THEN
    RETURN false;
  END IF;

  RETURN true;
END;
$function$;

CREATE POLICY case_regulator_boundary ON public.conduct_actions AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_alerts AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.module_staff_regulators(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]))) OR licensee_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_clusters AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.module_staff_regulators(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]))) OR licensee_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_emerging_risk_records AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_findings AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_interviews AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_investigations AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_monitoring_results AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_post_closure_monitoring AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_priority_scores AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_signals AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR (licensee_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.module_staff_regulators(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]))) OR licensee_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_supervision_annotations AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR licensee_id IS NULL OR licensee_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_ai_insights AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR (entity_id IS NULL AND (regulator_id IS NULL OR regulator_id=ANY((SELECT public.module_staff_regulators(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]))) OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_evidence AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_intelligence_reports AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR regulator_id IS NULL OR regulator_id=ANY((SELECT public.module_staff_regulators(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_reporting_adopted_narratives AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR regulator_id IS NULL OR regulator_id=ANY((SELECT public.module_staff_regulators(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.conduct_cluster_history AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR cluster_id IS NULL OR EXISTS(SELECT 1 FROM public.conduct_clusters p WHERE p.id=conduct_cluster_history.cluster_id));

CREATE POLICY case_regulator_boundary ON public.conduct_cluster_members AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR cluster_id IS NULL OR EXISTS(SELECT 1 FROM public.conduct_clusters p WHERE p.id=conduct_cluster_members.cluster_id));

CREATE POLICY case_regulator_boundary ON public.conduct_cluster_metrics AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR cluster_id IS NULL OR EXISTS(SELECT 1 FROM public.conduct_clusters p WHERE p.id=conduct_cluster_metrics.cluster_id));

CREATE POLICY case_regulator_boundary ON public.conduct_signal_alert_links AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR signal_id IS NULL OR EXISTS(SELECT 1 FROM public.conduct_signals p WHERE p.id=conduct_signal_alert_links.signal_id));

CREATE POLICY case_regulator_boundary ON public.conduct_signal_events AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR signal_id IS NULL OR EXISTS(SELECT 1 FROM public.conduct_signals p WHERE p.id=conduct_signal_events.signal_id));

CREATE POLICY case_regulator_boundary ON public.conduct_signal_evidence AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR signal_id IS NULL OR EXISTS(SELECT 1 FROM public.conduct_signals p WHERE p.id=conduct_signal_evidence.signal_id));

CREATE POLICY case_regulator_boundary ON public.conduct_signal_history AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR signal_id IS NULL OR EXISTS(SELECT 1 FROM public.conduct_signals p WHERE p.id=conduct_signal_history.signal_id));

CREATE POLICY case_regulator_boundary ON public.conduct_signal_sources AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR signal_id IS NULL OR EXISTS(SELECT 1 FROM public.conduct_signals p WHERE p.id=conduct_signal_sources.signal_id));

CREATE POLICY case_regulator_boundary ON public.conduct_investigation_closures AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR investigation_id IS NULL OR EXISTS(SELECT 1 FROM public.conduct_investigations p WHERE p.id=conduct_investigation_closures.investigation_id));

CREATE POLICY case_regulator_boundary ON public.prudential_actions AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.prudential_assessments AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.prudential_escalations AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.prudential_ewi_alerts AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.prudential_risk_of_record AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.prudential_stress_events AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.prudential_stress_scenario_runs AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.prudential_detection_runs AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.return_threshold_breaches AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]) OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['returns_management']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.return_threshold_breach_acknowledgements AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision']))::uuid[]) OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['returns_management']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.prudential_assessment_component_ratings AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR assessment_id IS NULL OR EXISTS(SELECT 1 FROM public.prudential_assessments p WHERE p.id=prudential_assessment_component_ratings.assessment_id));

CREATE POLICY case_regulator_boundary ON public.prudential_assessment_contributors AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR assessment_id IS NULL OR EXISTS(SELECT 1 FROM public.prudential_assessments p WHERE p.id=prudential_assessment_contributors.assessment_id));

CREATE POLICY case_regulator_boundary ON public.prudential_action_events AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR action_id IS NULL OR EXISTS(SELECT 1 FROM public.prudential_actions p WHERE p.id=prudential_action_events.action_id));

CREATE POLICY case_regulator_boundary ON public.prudential_action_reminders AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR action_id IS NULL OR EXISTS(SELECT 1 FROM public.prudential_actions p WHERE p.id=prudential_action_reminders.action_id));

CREATE POLICY case_regulator_boundary ON public.prudential_action_responses AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR action_id IS NULL OR EXISTS(SELECT 1 FROM public.prudential_actions p WHERE p.id=prudential_action_responses.action_id));

CREATE POLICY case_regulator_boundary ON public.resilience_arrangements AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['operational_resilience','prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.resilience_incidents AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['operational_resilience','prudential_supervision']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.inspections AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['inspection_management']))::uuid[]));

CREATE POLICY case_regulator_boundary ON public.enforcement_actions AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR entity_id IS NULL OR entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['enforcement_management']))::uuid[]) OR auth.uid() IN (referred_by,opened_by,assigned_to));

CREATE POLICY case_regulator_boundary ON public.examinations AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.supervisory_assessment AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.supervisory_consequence_decision AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.supervisory_finding AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.supervisory_outcome_evaluation AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.supervisory_reassessment_requirement AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.supervisory_remediation_action AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.supervisory_signal AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.supervisory_signal_review AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.entity_risk_state AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.entity_risk_state_movement AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('AML_CFT','AML') OR entity_id IS NULL
   OR (upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['market_conduct','market_conduct_investigation','conduct_alerts','conduct_investigations']))::uuid[])) OR (NOT upper(COALESCE(domain_code,'PRUDENTIAL')) IN ('CONDUCT','MARKET_CONDUCT') AND entity_id=ANY((SELECT public.module_entity_ids(auth.uid(),ARRAY['prudential_supervision','inspection_management']))::uuid[])));

CREATE POLICY case_regulator_boundary ON public.supervisory_plan AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR public.supervision_record_in_scope(auth.uid(),entity_ids,regulator_id,sector_id,domain_code) OR (regulator_id IS NULL AND cardinality(entity_ids)=0 AND auth.uid() IN (created_by,lead_officer_id)));

CREATE POLICY case_regulator_boundary ON public.supervisory_attention AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR public.supervision_record_in_scope(auth.uid(),entity_ids,regulator_id,sector_id,domain_code) OR (regulator_id IS NULL AND cardinality(COALESCE(entity_ids,'{}'))=0 AND auth.uid() IN (created_by,owner_id)));

CREATE POLICY case_regulator_boundary ON public.supervisory_intervention AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR public.supervision_record_in_scope(auth.uid(),CASE WHEN licensee_id IS NULL THEN '{}'::uuid[] ELSE ARRAY[licensee_id] END,regulator_id,sector_id,domain_code) OR (regulator_id IS NULL AND licensee_id IS NULL AND auth.uid() IN (proposed_by,owner_id)));

CREATE POLICY case_regulator_boundary ON public.supervisory_plan_assessment AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR plan_id IS NULL OR EXISTS(SELECT 1 FROM public.supervisory_plan p WHERE p.id=supervisory_plan_assessment.plan_id));

CREATE POLICY case_regulator_boundary ON public.supervisory_attention_origin AS RESTRICTIVE FOR ALL TO public
 USING ((SELECT public.case_scope_open(auth.uid())) OR attention_id IS NULL OR EXISTS(SELECT 1 FROM public.supervisory_attention p WHERE p.id=supervisory_attention_origin.attention_id));

-- Every writer, owner-rights routines included, stays inside the same boundary.
CREATE FUNCTION public.supervision_write_guard() RETURNS trigger
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE u uuid:=auth.uid(); r jsonb; p public.supervisory_plan; ok boolean; dom text; ent uuid; mods text[];
BEGIN
 r:=to_jsonb(CASE WHEN TG_OP='INSERT' THEN NEW ELSE OLD END);
 IF u IS NOT NULL AND NOT public.case_scope_open(u) THEN
  IF TG_TABLE_NAME IN ('supervisory_plan_item','supervisory_plan_change','supervisory_plan_assessment') THEN
   SELECT * INTO p FROM public.supervisory_plan WHERE id=(r->>'plan_id')::uuid; r:=to_jsonb(p);
  ELSIF TG_TABLE_NAME='supervisory_intervention' THEN r:=r||jsonb_build_object('entity_ids',CASE WHEN r->>'licensee_id' IS NULL THEN '[]'::jsonb ELSE jsonb_build_array(r->>'licensee_id') END,'created_by',r->>'proposed_by'); END IF;
  dom:=COALESCE(r->>'domain_code','PRUDENTIAL'); ent:=(r->>'entity_id')::uuid;
  IF r ? 'entity_ids' THEN
   -- A new record naming no institution, sector or regulator takes the author's regulator when there is exactly one.
   IF TG_OP='INSERT' AND TG_TABLE_NAME IN ('supervisory_plan','supervisory_attention','supervisory_intervention') AND NEW.regulator_id IS NULL AND NEW.sector_id IS NULL
      AND COALESCE(jsonb_array_length(NULLIF(r->'entity_ids','null'::jsonb)),0)=0 AND upper(dom) NOT IN ('AML_CFT','AML') AND cardinality(public.module_staff_regulators(u,public.supervision_modules(dom)))=1 THEN
    NEW.regulator_id:=(public.module_staff_regulators(u,public.supervision_modules(dom)))[1]; r:=r||jsonb_build_object('regulator_id',NEW.regulator_id);
   END IF;
   ok:=public.supervision_record_in_scope(u,ARRAY(SELECT x::uuid FROM jsonb_array_elements_text(COALESCE(NULLIF(r->'entity_ids','null'::jsonb),'[]'::jsonb)) x),(r->>'regulator_id')::uuid,(r->>'sector_id')::uuid,dom)
     OR (r->>'regulator_id' IS NULL AND COALESCE(jsonb_array_length(NULLIF(r->'entity_ids','null'::jsonb)),0)=0 AND u::text IN (r->>'created_by',r->>'lead_officer_id',r->>'owner_id'));
  ELSIF ent IS NULL THEN ok:=true;
  ELSE
   mods:=public.supervision_modules(dom)||CASE WHEN TG_TABLE_NAME='examinations' THEN '{}'::text[] ELSE ARRAY['enforcement_management','returns_management','market_conduct','complaint_management'] END;
   ok:=(r ? 'domain_code' AND upper(dom) IN ('AML_CFT','AML')) OR public.module_entity_in_scope(u,ent,mods) OR public.supervision_entity_in_scope(u,ent,CASE WHEN upper(dom) IN ('AML_CFT','AML') THEN 'PRUDENTIAL' ELSE dom END)
     OR (TG_TABLE_NAME='enforcement_actions' AND (public.module_entity_in_scope(u,ent,ARRAY['enforcement_management']) OR u::text IN (r->>'referred_by',r->>'opened_by',r->>'assigned_to')));
  END IF;
  IF NOT COALESCE(ok,false) THEN RAISE EXCEPTION 'not_authorized: this record is outside your regulator or responsibilities' USING ERRCODE='42501'; END IF;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END $f$;
REVOKE ALL ON FUNCTION public.supervision_write_guard() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.supervisory_plan FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.supervisory_plan_item FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.supervisory_plan_change FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.supervisory_plan_assessment FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.supervisory_intervention FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.supervisory_attention FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.examinations FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.supervisory_finding FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.supervisory_remediation_action FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_assessments FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_actions FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_escalations FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
CREATE TRIGGER trg_supervision_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.enforcement_actions FOR EACH ROW EXECUTE FUNCTION public.supervision_write_guard();
