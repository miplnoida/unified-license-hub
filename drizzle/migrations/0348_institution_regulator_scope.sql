-- Institutions and licences follow the staff member's authorised regulators.
-- "View all institutions" stays an explicit right to the institution and licence record only; case files,
-- fees, decisions, documents and every action need the regulator (or a recorded supervision assignment).
-- AML/CFT readers keep the institution and licence records they have today.

CREATE FUNCTION public.institution_staff_regulators(_user uuid) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE(array_agg(DISTINCT r),'{}'::uuid[]) FROM (
  SELECT unnest(public.sec_user_regulators(_user)) r
  UNION SELECT unnest(public.staff_application_regulators(_user,'licensing'))) x WHERE r IS NOT NULL $f$;

-- Every regulator an institution answers to: supervision, sector, return duties and the licences it holds.
CREATE FUNCTION public.institution_regulator_ids(_entity uuid) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE(array_agg(DISTINCT r),'{}'::uuid[]) FROM (
  SELECT unnest(public.sec_entity_regulators(_entity)) r
  UNION SELECT COALESCE(l.regulator_id,(public.application_responsibility_scope(l.application_id)).regulator_id)
    FROM public.licenses l WHERE l.id IN (SELECT el.license_id FROM public.entity_licenses el WHERE el.entity_id=_entity
      UNION SELECT e.license_id FROM public.licensees e WHERE e.id=_entity)) x WHERE r IS NOT NULL $f$;

CREATE FUNCTION public.license_regulator_of(_license uuid) RETURNS uuid
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT COALESCE(l.regulator_id,(public.application_responsibility_scope(l.application_id)).regulator_id,
        (SELECT s.regulator_id FROM public.sectors s WHERE s.id=l.sector_id))
   FROM public.licenses l WHERE l.id=_license $f$;

-- True when no institution limit applies: not staff (their own rules decide), Super Administrator, or, for the
-- record itself, an explicit right to every institution or an AML/CFT reader.
CREATE FUNCTION public.institution_scope_open(_user uuid,_kind text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT _user IS NOT NULL AND (public.is_super_admin(_user) OR NOT public.is_internal_staff(_user)
   OR (_kind='record' AND (public.has_permission(_user,'licensee_management','view_all_entities')
        OR public.has_permission(_user,'license_management','view_all_entities')
        OR public.has_permission(_user,'aml_supervision','view')))) $f$;

-- Institutions a staff member reaches through a regulator, a supervision assignment or their own membership.
CREATE FUNCTION public.institution_scope_ids(_user uuid) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 WITH regs AS (SELECT public.institution_staff_regulators(_user) r)
 SELECT COALESCE(array_agg(DISTINCT id),'{}'::uuid[]) FROM (
  SELECT l.id FROM public.licensees l JOIN public.sectors s ON s.id=l.sector_id, regs WHERE s.regulator_id=ANY(regs.r)
  UNION SELECT a.entity_id FROM public.entity_supervision_assignments a, regs WHERE a.regulator_id=ANY(regs.r) AND lower(COALESCE(a.status,'active')) IN ('active','current','primary')
     AND (a.effective_from IS NULL OR a.effective_from::date<=CURRENT_DATE) AND (a.effective_to IS NULL OR a.effective_to::date>=CURRENT_DATE)
  UNION SELECT o.entity_id FROM public.entity_reporting_obligations o JOIN public.return_definitions d ON d.id=o.return_definition_id, regs WHERE d.regulator_id=ANY(regs.r)
  UNION SELECT x.entity_id FROM (SELECT el.entity_id,el.license_id FROM public.entity_licenses el UNION SELECT e.id,e.license_id FROM public.licensees e WHERE e.license_id IS NOT NULL) x
     JOIN public.licenses l ON l.id=x.license_id LEFT JOIN public.applications ap ON ap.id=l.application_id, regs
     WHERE COALESCE(l.regulator_id,ap.regulator_id,CASE WHEN l.application_id IS NOT NULL THEN (public.application_responsibility_scope(l.application_id)).regulator_id END)=ANY(regs.r)
  UNION SELECT a.entity_id FROM public.entity_supervision_assignments a WHERE COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id)
  UNION SELECT l.id FROM public.licensees l WHERE _user IN (l.lead_regulator_id,l.regulator_officer_id,l.alternate_regulator_id,l.assigned_supervisor_id)
  UNION SELECT p.licensee_id FROM public.profiles p WHERE p.id=_user
  UNION SELECT m.licensee_id FROM public.ppoc_entity_mappings m WHERE m.ppoc_user_id=_user AND m.is_active
  UNION SELECT m.entity_id FROM public.entity_user_memberships m WHERE m.user_id=_user AND public.entity_membership_current(m.status,m.effective_from,m.effective_to)
  UNION SELECT u.entity_id FROM public.entity_user_access u WHERE u.user_id=_user AND public.entity_link_current(u.is_active,u.start_date,u.end_date)
 ) z WHERE id IS NOT NULL $f$;

CREATE FUNCTION public.institution_in_scope(_user uuid,_entity uuid,_kind text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT _user IS NOT NULL AND _entity IS NOT NULL AND (public.institution_scope_open(_user,_kind)
  OR public.institution_regulator_ids(_entity) && public.institution_staff_regulators(_user)
  OR EXISTS(SELECT 1 FROM public.entity_supervision_assignments a WHERE a.entity_id=_entity AND COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))
  OR EXISTS(SELECT 1 FROM public.licensees l WHERE l.id=_entity AND _user IN (l.lead_regulator_id,l.regulator_officer_id,l.alternate_regulator_id,l.assigned_supervisor_id))
  OR EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=_user AND p.licensee_id=_entity)
  OR EXISTS(SELECT 1 FROM public.ppoc_entity_mappings m WHERE m.ppoc_user_id=_user AND m.licensee_id=_entity AND m.is_active)
  OR EXISTS(SELECT 1 FROM public.entity_user_memberships m WHERE m.user_id=_user AND m.entity_id=_entity AND public.entity_membership_current(m.status,m.effective_from,m.effective_to))
  OR EXISTS(SELECT 1 FROM public.entity_user_access u WHERE u.user_id=_user AND u.entity_id=_entity AND public.entity_link_current(u.is_active,u.start_date,u.end_date))) $f$;

-- Licences whose own regulator the staff member covers, or whose institution they supervise by assignment.
CREATE FUNCTION public.license_case_in_scope(_user uuid,_license uuid) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT _user IS NOT NULL AND _license IS NOT NULL AND (public.institution_scope_open(_user,'case')
  OR public.license_regulator_of(_license)=ANY(public.institution_staff_regulators(_user))
  OR EXISTS(SELECT 1 FROM public.licenses l WHERE l.id=_license AND l.holder_id=_user)
  OR EXISTS(SELECT 1 FROM public.entity_supervision_assignments a WHERE a.entity_id=public.entity_for_license(_license) AND COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))) $f$;

CREATE FUNCTION public.license_scope_ids(_user uuid) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 WITH regs AS (SELECT public.institution_staff_regulators(_user) r), mine AS (
   SELECT a.entity_id FROM public.entity_supervision_assignments a WHERE COALESCE(a.status,'active')='active' AND (a.effective_to IS NULL OR a.effective_to>now())
     AND _user IN (a.lead_supervisor_user_id,a.alternate_supervisor_user_id,a.supervisor_id))
 SELECT COALESCE(array_agg(DISTINCT id),'{}'::uuid[]) FROM (
  SELECT l.id FROM public.licenses l LEFT JOIN public.applications ap ON ap.id=l.application_id LEFT JOIN public.sectors s ON s.id=l.sector_id, regs
   WHERE COALESCE(l.regulator_id,ap.regulator_id,CASE WHEN l.application_id IS NOT NULL THEN (public.application_responsibility_scope(l.application_id)).regulator_id END,s.regulator_id)=ANY(regs.r)
  UNION SELECT l.id FROM public.licenses l WHERE l.holder_id=_user
  UNION SELECT el.license_id FROM public.entity_licenses el WHERE el.entity_id IN (SELECT entity_id FROM mine)
  UNION SELECT e.license_id FROM public.licensees e WHERE e.id IN (SELECT entity_id FROM mine)
 ) z WHERE id IS NOT NULL $f$;

-- Institutions read in lists by a general role; scoped, assigned and explicit rights keep the per-record rule.
CREATE FUNCTION public.licensee_read_ids(_user uuid) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT CASE WHEN _user IS NOT NULL AND NOT public.has_external_role(_user) AND (
    (public.has_permission(_user,'licensee_management','view') AND public.user_scope_for(_user,'licensee_management','view')->>'scope'='all')
    OR (public.has_permission(_user,'license_management','view') AND public.user_scope_for(_user,'license_management','view')->>'scope'='all'))
  THEN public.institution_scope_ids(_user) ELSE '{}'::uuid[] END $f$;
CREATE FUNCTION public.license_read_ids(_user uuid) RETURNS uuid[]
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT CASE WHEN _user IS NOT NULL AND public.has_permission(_user,'license_management','view') AND public.user_scope_for(_user,'license_management','view')->>'scope'='all'
  THEN public.license_scope_ids(_user) ELSE '{}'::uuid[] END $f$;

CREATE FUNCTION public.institution_scope_require(_entity uuid,_kind text) RETURNS void
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
BEGIN
 IF auth.uid() IS NOT NULL AND EXISTS(SELECT 1 FROM public.licensees WHERE id=_entity) AND NOT public.institution_in_scope(auth.uid(),_entity,_kind) THEN
  RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
END $f$;
CREATE FUNCTION public.license_scope_require(_license uuid) RETURNS void
 LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
BEGIN
 IF auth.uid() IS NOT NULL AND EXISTS(SELECT 1 FROM public.licenses WHERE id=_license) AND NOT public.license_case_in_scope(auth.uid(),_license) THEN
  RAISE EXCEPTION 'This licence belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
END $f$;

-- Institution profile sections: the record needs the record scope, everything else the regulator or that
-- area's own explicit "all institutions" right. AML/CFT sections are unchanged.
CREATE FUNCTION public.e360_section_in_scope(_user uuid,_entity uuid,_section text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT public.e360_section_allowed(_user,_section) AND (_section LIKE 'aml%' OR CASE
   WHEN _section IN ('overview','identity','business_profile','licences','ownership','relationships','governance','timeline','provenance') THEN public.institution_in_scope(_user,_entity,'record')
   ELSE public.institution_in_scope(_user,_entity,'case') OR public.has_permission(_user,CASE
      WHEN _section LIKE 'fit_and_proper%' THEN 'fit_and_proper' WHEN _section IN ('prudential','risk','supervision') THEN 'prudential_supervision'
      WHEN _section='returns' THEN 'returns_management' WHEN _section='examinations' THEN 'inspection_management'
      WHEN _section='enforcement' THEN 'enforcement_management' WHEN _section='market_conduct' THEN 'market_conduct' ELSE 'none' END,'view_all_entities') END) $f$;

CREATE FUNCTION public.institution_file_within_scope(_user uuid,_name text) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT public.institution_scope_open(_user,'case') OR NOT EXISTS(SELECT 1 FROM public.file_uploads f WHERE f.file_path=_name AND public.safe_uuid(f.entity_id::text) IS NOT NULL AND (
    (lower(f.entity_type) IN ('licensee','entity','institution') AND NOT public.institution_in_scope(_user,public.safe_uuid(f.entity_id::text),'case'))
    OR (lower(f.entity_type) IN ('license','licence') AND NOT public.license_case_in_scope(_user,public.safe_uuid(f.entity_id::text))))) $f$;

-- Changes made through any routine: staff of another regulator are refused at the record itself.
CREATE FUNCTION public.trg_license_regulator_guard() RETURNS trigger
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE lic uuid;
BEGIN
 IF auth.uid() IS NOT NULL THEN
  lic:=CASE WHEN TG_TABLE_NAME='licenses' THEN (to_jsonb(CASE WHEN TG_OP='DELETE' THEN OLD ELSE NEW END)->>'id')::uuid
            ELSE (to_jsonb(CASE WHEN TG_OP='DELETE' THEN OLD ELSE NEW END)->>'license_id')::uuid END;
  IF lic IS NOT NULL AND EXISTS(SELECT 1 FROM public.licenses WHERE id=lic) AND NOT public.license_case_in_scope(auth.uid(),lic) THEN
   RAISE EXCEPTION 'This licence belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 END IF;
 RETURN CASE WHEN TG_OP='DELETE' THEN OLD ELSE NEW END;
END $f$;
CREATE FUNCTION public.trg_institution_regulator_guard() RETURNS trigger
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE ent uuid;
BEGIN
 IF auth.uid() IS NOT NULL THEN
  ent:=CASE WHEN TG_TABLE_NAME='licensees' THEN (to_jsonb(OLD)->>'id')::uuid ELSE (to_jsonb(CASE WHEN TG_OP='DELETE' THEN OLD ELSE NEW END)->>'entity_id')::uuid END;
  -- An institution still being created has no regulator yet; its own routines decide who may create it.
  IF ent IS NOT NULL AND cardinality(public.institution_regulator_ids(ent))>0 AND NOT public.institution_in_scope(auth.uid(),ent,'case')
     AND NOT public.has_permission(auth.uid(),'entity_resolution','approve') THEN
   RAISE EXCEPTION 'This institution belongs to a regulator you are not authorised for.' USING ERRCODE='42501'; END IF;
 END IF;
 RETURN CASE WHEN TG_OP='DELETE' THEN OLD ELSE NEW END;
END $f$;

CREATE OR REPLACE FUNCTION public.entity360_as_of(_entity_id uuid, _as_of timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE u uuid := auth.uid();
BEGIN
  PERFORM public.institution_scope_require(_entity_id,'record');
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_allowed(u,'overview') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  RETURN jsonb_build_object(
    'as_of', _as_of,
    'identity', public.entity360_section(_entity_id,'identity',_as_of,500,0) -> 'rows',
    'business_profile', public.entity360_section(_entity_id,'business_profile',_as_of,500,0) -> 'rows',
    'licences', public.entity360_section(_entity_id,'licences',_as_of,500,0) -> 'rows',
    'ownership', public.entity360_section(_entity_id,'ownership',_as_of,500,0) -> 'rows',
    'relationships', public.entity360_section(_entity_id,'relationships',_as_of,500,0) -> 'rows',
    'governance', public.entity360_section(_entity_id,'governance',_as_of,500,0) -> 'rows'
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.people_access_entity_overview(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  PERFORM public.institution_scope_require(_entity_id,'record');
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED');
  END IF;
  IF NOT (public.is_super_admin(v_uid)
          OR public.has_permission(v_uid,'user_management','view')
          OR public.has_permission(v_uid,'licensee_management','view')) THEN
    RETURN jsonb_build_object('error','Not allowed','code','FORBIDDEN');
  END IF;

  RETURN jsonb_build_object(
    'entity', (SELECT jsonb_build_object('id', l.id, 'name', l.name, 'status', l.status,
                        'sector_id', l.sector_id, 'sub_sector_id', l.sub_sector_id)
                 FROM public.licensees l WHERE l.id = _entity_id),
    'memberships', (
      SELECT coalesce(jsonb_agg(jsonb_build_object(
               'id', m.id, 'user_id', m.user_id,
               'user_name', coalesce(p.full_name, p.email), 'email', p.email,
               'membership_role', mr.label, 'membership_role_key', mr.key,
               'is_primary_representative', mr.is_primary_representative,
               'status', m.status,
               'effective_from', m.effective_from, 'effective_to', m.effective_to,
               'expired', m.effective_to IS NOT NULL AND m.effective_to <= now(),
               'capabilities', (SELECT coalesce(jsonb_agg(rp.capability ORDER BY rp.capability),'[]'::jsonb)
                                  FROM public.entity_membership_role_permissions rp
                                 WHERE rp.membership_role_id = m.membership_role_id))
               ORDER BY m.created_at DESC),'[]'::jsonb)
        FROM public.entity_user_memberships m
        LEFT JOIN public.entity_membership_roles mr ON mr.id = m.membership_role_id
        LEFT JOIN public.profiles p ON p.id = m.user_id
       WHERE m.entity_id = _entity_id),
    'portal_access', (
      SELECT coalesce(jsonb_agg(jsonb_build_object(
               'user_id', a.user_id, 'user_name', coalesce(p.full_name, p.email),
               'access_type', a.access_type, 'is_active', a.is_active,
               'start_date', a.start_date, 'end_date', a.end_date) ORDER BY a.created_at DESC),'[]'::jsonb)
        FROM public.entity_user_access a
        LEFT JOIN public.profiles p ON p.id = a.user_id
       WHERE a.entity_id = _entity_id),
    'supervision_ownership', (
      SELECT coalesce(jsonb_agg(jsonb_build_object(
               'assignment_id', e.id, 'regulator_id', e.regulator_id,
               'regulatory_function_id', e.regulatory_function_id,
               'lead_supervisor_user_id', e.lead_supervisor_user_id,
               'alternate_supervisor_user_id', e.alternate_supervisor_user_id,
               'team_id', e.team_id, 'is_primary', e.is_primary, 'status', e.status)
               ORDER BY e.created_at DESC),'[]'::jsonb)
        FROM public.entity_supervision_assignments e
       WHERE e.entity_id = _entity_id AND e.status = 'active'),
    'access_history', (
      SELECT coalesce(jsonb_agg(jsonb_build_object('action', a.action, 'entity_type', a.entity_type,
               'created_at', a.created_at, 'metadata', a.metadata) ORDER BY a.created_at DESC),'[]'::jsonb)
        FROM (SELECT * FROM public.audit_logs
               WHERE entity_id = _entity_id::text
                 AND entity_type IN ('entity_user_memberships','entity_user_access','licensees')
               ORDER BY created_at DESC LIMIT 50) a),
    'read_model', 'people_access_entity_overview',
    'is_authoritative_source', false);
END;
$function$;

CREATE OR REPLACE FUNCTION public.entity_ownership_network(_entity_id uuid, _as_of date DEFAULT CURRENT_DATE, _max_depth integer DEFAULT 10, _max_nodes integer DEFAULT 300)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); v_reg uuid;
BEGIN
  PERFORM public.institution_scope_require(_entity_id,'record');
  IF uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF _entity_id IS NULL THEN RAISE EXCEPTION 'ENTITY_REQUIRED' USING ERRCODE='22023'; END IF;
  IF _max_depth IS NULL OR _max_depth < 1 OR _max_depth > 25 THEN
    RAISE EXCEPTION 'INVALID_DEPTH_LIMIT' USING ERRCODE='22023';
  END IF;
  IF _max_nodes IS NULL OR _max_nodes < 1 OR _max_nodes > 1000 THEN
    RAISE EXCEPTION 'INVALID_NODE_LIMIT' USING ERRCODE='22023';
  END IF;

  -- internal only: entity memberships never reach the network
  IF NOT (public.is_super_admin(uid) OR (public.sec_is_internal_user(uid) AND public.has_permission(uid,'entity_structure','view'))) THEN
    RAISE EXCEPTION 'PERMISSION_DENIED' USING ERRCODE='42501';
  END IF;
  v_reg := public.entity_reporting_regulator(_entity_id);
  IF NOT public.regulatory_scope_allows(uid,'entity_structure','view', v_reg, NULL, NULL, _entity_id, NULL) THEN
    RAISE EXCEPTION 'REGULATOR_SCOPE_DENIED' USING ERRCODE='42501';
  END IF;

  RETURN public.entity_ownership_network_core(_entity_id, COALESCE(_as_of, CURRENT_DATE), _max_depth, _max_nodes, uid);
END $function$;

CREATE OR REPLACE FUNCTION public.entity_ubo_resolve(_entity_id uuid, _as_of date DEFAULT CURRENT_DATE, _max_depth integer DEFAULT 10, _max_nodes integer DEFAULT 300)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid(); v_reg uuid; v_pol jsonb; v_p jsonb; v_net jsonb;
  v_ubos jsonb; v_unres jsonb; v_ot numeric; v_vt numeric; v_ctrl boolean;
BEGIN
  PERFORM public.institution_scope_require(_entity_id,'record');
  IF uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF _max_depth IS NULL OR _max_depth < 1 OR _max_depth > 25 THEN
    RAISE EXCEPTION 'INVALID_DEPTH_LIMIT' USING ERRCODE='22023';
  END IF;
  IF _max_nodes IS NULL OR _max_nodes < 1 OR _max_nodes > 1000 THEN
    RAISE EXCEPTION 'INVALID_NODE_LIMIT' USING ERRCODE='22023';
  END IF;
  IF NOT (public.is_super_admin(uid) OR public.has_permission(uid,'entity_structure','view')) THEN
    RAISE EXCEPTION 'PERMISSION_DENIED' USING ERRCODE='42501';
  END IF;
  v_reg := public.entity_reporting_regulator(_entity_id);
  IF NOT public.regulatory_scope_allows(uid,'entity_structure','view', v_reg, NULL, NULL, _entity_id, NULL) THEN
    RAISE EXCEPTION 'REGULATOR_SCOPE_DENIED' USING ERRCODE='42501';
  END IF;

  v_pol := public.ubo_policy_resolve(v_reg, COALESCE(_as_of, CURRENT_DATE));
  IF v_pol->>'status' <> 'RESOLVED' THEN
    RETURN jsonb_build_object('status','CONFIGURATION_REQUIRED','entity_id',_entity_id,
      'regulator_id', v_reg, 'as_of', COALESCE(_as_of, CURRENT_DATE),
      'reason','UBO_POLICY_NOT_CONFIGURED','policy', NULL,
      'ubos','[]'::jsonb,'unresolved','[]'::jsonb);
  END IF;
  v_p := v_pol->'policy';
  v_ot := (v_p->>'ownership_threshold')::numeric;
  v_vt := (v_p->>'voting_threshold')::numeric;
  v_ctrl := (v_p->>'control_test_enabled')::boolean;

  v_net := public.entity_ownership_network_core(_entity_id, COALESCE(_as_of, CURRENT_DATE), _max_depth, _max_nodes, uid);

  -- A natural person is a COMPLETE terminal owner, but termination alone never
  -- qualifies anyone as a UBO: qualification is governed by the policy only.
  SELECT COALESCE(jsonb_agg(x ORDER BY ord DESC, pid), '[]'::jsonb) INTO v_ubos FROM (
    SELECT (n->>'party_id')::uuid pid,
           COALESCE((n->>'economic_percentage')::numeric,0) ord,
           n || jsonb_build_object('qualification_reasons', r.reasons,
                                   'path_metadata', r.meta) AS x
      FROM jsonb_array_elements(v_net->'nodes') n
      CROSS JOIN LATERAL (
        SELECT (CASE WHEN COALESCE((n->>'economic_percentage')::numeric,0) >= v_ot
                     THEN jsonb_build_array('ECONOMIC_THRESHOLD') ELSE '[]'::jsonb END
             || CASE WHEN COALESCE((n->>'voting_percentage')::numeric,0) >= v_vt
                     THEN jsonb_build_array('VOTING_THRESHOLD') ELSE '[]'::jsonb END
             || CASE WHEN v_ctrl AND COALESCE((n->>'controller_on_path')::boolean,false)
                     THEN jsonb_build_array('CONTROL_DETERMINATION') ELSE '[]'::jsonb END
               ) AS reasons,
               (CASE WHEN COALESCE((n->>'is_natural_person')::boolean,false)
                       AND COALESCE((n->>'terminal')::boolean,false)
                     THEN jsonb_build_array('NATURAL_PERSON_TERMINATION') ELSE '[]'::jsonb END
               ) AS meta) r
     WHERE jsonb_array_length(r.reasons) > 0
  ) s;

  SELECT COALESCE(jsonb_agg(x ORDER BY pid), '[]'::jsonb) INTO v_unres FROM (
    SELECT (n->>'party_id')::uuid pid,
      jsonb_build_object('party_id', n->'party_id', 'display_name', n->'display_name',
        'party_kind', n->'party_kind', 'min_depth', n->'min_depth',
        'economic_percentage', n->'economic_percentage',
        'reason', CASE
          WHEN COALESCE((n->>'is_legal_arrangement')::boolean,false) THEN 'TRUST_LEGAL_ARRANGEMENT'
          WHEN COALESCE((n->>'is_regulated')::boolean,false) THEN 'NO_UPSTREAM_DATA'
          ELSE 'FOREIGN_UNIDENTIFIED' END) AS x
      FROM jsonb_array_elements(v_net->'nodes') n
     WHERE COALESCE((n->>'terminal')::boolean,false)
       AND NOT COALESCE((n->>'is_natural_person')::boolean,false)
  ) s;

  IF COALESCE((v_net->>'cycle_detected')::boolean,false) THEN
    v_unres := v_unres || jsonb_build_array(jsonb_build_object('reason','CYCLE','detail', v_net->'cycles'));
  END IF;
  IF (v_net->'truncation_reasons') @> '["DEPTH_LIMIT"]'::jsonb THEN
    v_unres := v_unres || jsonb_build_array(jsonb_build_object('reason','DEPTH_LIMIT','detail', v_net->'frontier'));
  END IF;
  IF (v_net->'truncation_reasons') @> '["NODE_LIMIT"]'::jsonb THEN
    v_unres := v_unres || jsonb_build_array(jsonb_build_object('reason','NODE_LIMIT',
      'detail', jsonb_build_object('discovered', v_net->'discovered_node_count',
                                   'returned', v_net->'node_count')));
  END IF;
  IF (v_net->'truncation_reasons') @> '["REGULATOR_SCOPE_RESTRICTED"]'::jsonb THEN
    v_unres := v_unres || jsonb_build_array(jsonb_build_object('reason','REGULATOR_SCOPE_RESTRICTED',
      'detail', jsonb_build_object('restricted_node_count', v_net->'restricted_node_count')));
  END IF;

  RETURN jsonb_build_object('status','RESOLVED','entity_id',_entity_id,'regulator_id',v_reg,
    'as_of', COALESCE(_as_of, CURRENT_DATE), 'policy', v_p,
    'ubos', v_ubos, 'unresolved', v_unres,
    'truncated', v_net->'truncated', 'cycle_detected', v_net->'cycle_detected',
    'network_node_count', v_net->'node_count');
END $function$;

CREATE OR REPLACE FUNCTION public.entity_identifier_register(_entity_id uuid, _identifier_type_key text, _identifier_value text, _jurisdiction_id uuid DEFAULT NULL::uuid, _issuer_key text DEFAULT NULL::text, _is_primary boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  t public.entity_identifier_types%ROWTYPE;
  st_label text;
  new_id uuid := gen_random_uuid();
  v_status text;
  v_reg uuid;
BEGIN
  PERFORM public.institution_scope_require(_entity_id,'record');
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_allowed(u, 'identity') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO t FROM public.entity_identifier_types
  WHERE key = _identifier_type_key AND is_active;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'unknown_or_inactive_identifier_type: %', _identifier_type_key USING ERRCODE = '22023';
  END IF;

  IF _identifier_value IS NULL OR btrim(_identifier_value) = '' THEN
    RAISE EXCEPTION 'identifier_value_required' USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = _entity_id) THEN
    RAISE EXCEPTION 'entity_not_found' USING ERRCODE = '22023';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.entity_identifiers i
    WHERE i.entity_id = _entity_id
      AND i.identifier_type_id = t.id
      AND i.effective_to IS NULL
  ) THEN
    RAISE EXCEPTION 'duplicate_active_identifier_for_type' USING ERRCODE = '23505';
  END IF;

  -- Regulator-scoped identifiers key off the canonical regulator BODY only.
  IF t.uniqueness_scope = 'REGULATOR' THEN
    BEGIN
      v_reg := (public.entity_regulator_body_resolve(_entity_id, CURRENT_DATE, NULL, NULL)->>'regulator_id')::uuid;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'identifier_regulator_unresolved' USING ERRCODE = '22023',
        DETAIL = 'This entity requires a regulator body for a regulator-scoped identifier and none can be resolved unambiguously.';
    END;
    IF v_reg IS NULL THEN
      RAISE EXCEPTION 'identifier_regulator_unresolved' USING ERRCODE = '22023';
    END IF;
  END IF;

  SELECT s.label INTO st_label
  FROM public.licensees l
  LEFT JOIN public.entity_identity_statuses s ON s.id = l.identity_status_id
  WHERE l.id = _entity_id;

  v_status := CASE st_label
    WHEN 'Verified' THEN 'VERIFIED'
    WHEN 'Provisional' THEN 'PROVISIONAL'
    WHEN 'Disputed' THEN 'DISPUTED'
    ELSE 'UNVERIFIED'
  END;

  IF _is_primary THEN
    UPDATE public.entity_identifiers
    SET is_primary = false, updated_at = now()
    WHERE entity_id = _entity_id AND is_primary AND effective_to IS NULL;
  END IF;

  INSERT INTO public.entity_identifiers (
    id, entity_id, identifier_type_id, identifier_value, normalized_value,
    uniqueness_scope, jurisdiction_id, issuer_key, regulator_id,
    is_primary, verification_status, effective_from, source_type, source_reference
  ) VALUES (
    new_id, _entity_id, t.id, _identifier_value,
    CASE t.normalization_strategy
      WHEN 'DIGITS_ONLY' THEN regexp_replace(_identifier_value, '\D', '', 'g')
      WHEN 'UPPER_ALPHANUMERIC' THEN upper(regexp_replace(_identifier_value, '[^A-Za-z0-9]', '', 'g'))
      WHEN 'UPPER_TRIM' THEN upper(btrim(_identifier_value))
      ELSE upper(btrim(_identifier_value))
    END,
    t.uniqueness_scope, _jurisdiction_id, _issuer_key, v_reg,
    _is_primary, v_status, now(), 'MANUAL', 'E360-IDENTITY-UI'
  );

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, new_value, metadata)
  VALUES (u, 'ENTITY_IDENTIFIER_REGISTERED', 'entity_identifiers', new_id::text,
          jsonb_build_object('entity_id', _entity_id, 'identifier_type', _identifier_type_key,
                             'identifier_value', _identifier_value, 'is_primary', _is_primary,
                             'verification_status', v_status, 'regulator_id', v_reg),
          jsonb_build_object('source', 'entity360_identity_section'));

  RETURN jsonb_build_object('id', new_id, 'verification_status', v_status, 'regulator_id', v_reg);
END $function$;

CREATE OR REPLACE FUNCTION public.entity_set_publication_policy(_entity_id uuid, _policy_key text, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_policy uuid; v_old uuid;
BEGIN
  PERFORM public.institution_scope_require(_entity_id,'case');
  IF NOT public.sec_has_permission(auth.uid(), 'licensee_management', 'edit') THEN
    RAISE EXCEPTION 'licensee_management.edit required' USING ERRCODE='42501';
  END IF;
  SELECT id INTO v_policy FROM public.registry_publication_policies WHERE key = _policy_key AND is_active;
  IF v_policy IS NULL THEN RAISE EXCEPTION 'Unknown publication policy %', _policy_key USING ERRCODE='22023'; END IF;
  SELECT publication_policy_id INTO v_old FROM public.licensees WHERE id = _entity_id;
  UPDATE public.licensees SET publication_policy_id = v_policy, updated_at = now() WHERE id = _entity_id;
  PERFORM public.create_audit_log(auth.uid(), 'entity.publication_policy.changed', 'licensee', _entity_id::text,
    jsonb_build_object('policy_id', v_old), jsonb_build_object('policy_key', _policy_key, 'reason', _reason), '{}'::jsonb);
  RETURN jsonb_build_object('entity_id', _entity_id, 'publication_policy', _policy_key);
END $function$;

CREATE OR REPLACE FUNCTION public.entity_change_set_create(_entity_id uuid, _items jsonb, _origin_type text DEFAULT 'FORM_SUBMISSION'::text, _summary text DEFAULT NULL::text, _effective_date date DEFAULT NULL::date, _source_submission_id uuid DEFAULT NULL::uuid, _source_form_version_id uuid DEFAULT NULL::uuid, _application_id uuid DEFAULT NULL::uuid, _regulatory_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_cs record; v_item jsonb; v_seq int := 0; v_baseline int;
BEGIN
  PERFORM public.institution_scope_require(_entity_id,'case');
  PERFORM public.wb_require('entity_structure','propose', _entity_id, 'submit_structural_form');
  SELECT structure_version INTO v_baseline FROM public.licensees WHERE id = _entity_id;
  IF v_baseline IS NULL THEN RAISE EXCEPTION 'Entity not found'; END IF;

  INSERT INTO public.entity_change_sets (entity_id, origin_type, application_id, regulatory_request_id,
    source_submission_id, source_form_version_id, summary, effective_date, baseline_version, created_by,
    status)
  VALUES (_entity_id, _origin_type, _application_id, _regulatory_request_id, _source_submission_id,
    _source_form_version_id, _summary, _effective_date, v_baseline, public.workflow_effect_actor(), 'DRAFT')
  RETURNING * INTO v_cs;

  FOR v_item IN SELECT * FROM jsonb_array_elements(COALESCE(_items,'[]'::jsonb)) LOOP
    v_seq := v_seq + 1;
    INSERT INTO public.entity_change_items (change_set_id, change_type, operation, data_concept_id,
      target_table, target_record_id, current_value, proposed_value, effective_from, effective_to,
      source_submission_id, form_field_definition_id, sequence)
    VALUES (v_cs.id, v_item->>'change_type', COALESCE(v_item->>'operation','UPSERT'),
      NULLIF(v_item->>'data_concept_id','')::uuid, v_item->>'target_table',
      NULLIF(v_item->>'target_record_id','')::uuid, v_item->'current_value',
      COALESCE(v_item->'proposed_value','{}'::jsonb),
      NULLIF(v_item->>'effective_from','')::timestamptz, NULLIF(v_item->>'effective_to','')::timestamptz,
      _source_submission_id, NULLIF(v_item->>'form_field_definition_id','')::uuid, v_seq);
  END LOOP;

  PERFORM public.create_audit_log(public.workflow_effect_actor(),'entity.change_set.created','entity_change_set',v_cs.id::text,NULL,
    jsonb_build_object('entity_id',_entity_id,'items',v_seq,'origin',_origin_type),NULL);
  RETURN jsonb_build_object('success',true,'change_set_id',v_cs.id,'items',v_seq);
END $function$;

CREATE OR REPLACE FUNCTION public.entity_change_propose(_entity_id uuid, _change_kind text, _details jsonb, _summary text, _evidence jsonb, _effective_date date DEFAULT NULL::date, _regulatory_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_party uuid; v_item jsonb; v_cs jsonb; v_id uuid; v_num text; v_ev jsonb; v_path text;
  v_concept uuid; v_cur text; v_addr text; v_name text; v_kind text; v_owned uuid;
  v_ec text; v_vt text; v_type uuid; v_d jsonb := COALESCE(_details, '{}'::jsonb);
BEGIN
  PERFORM public.institution_scope_require(_entity_id,'case');
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501'; END IF;
  IF NOT public.entity_change_can_propose(_entity_id) THEN
    RAISE EXCEPTION 'Not authorized: entity_structure.propose' USING ERRCODE = '42501';
  END IF;
  SELECT party_id INTO v_party FROM public.licensees WHERE id = _entity_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Entity not found' USING ERRCODE = '22023'; END IF;

  IF btrim(COALESCE(_summary,'')) = '' THEN
    RAISE EXCEPTION 'A reason for the change is required' USING ERRCODE = '22023';
  END IF;
  IF length(_summary) > 1000 THEN
    RAISE EXCEPTION 'The reason must be 1000 characters or fewer' USING ERRCODE = '22023';
  END IF;
  IF _evidence IS NULL OR jsonb_typeof(_evidence) <> 'array' OR jsonb_array_length(_evidence) = 0 THEN
    RAISE EXCEPTION 'A supporting document is required' USING ERRCODE = '22023';
  END IF;
  IF jsonb_array_length(_evidence) > 5 THEN
    RAISE EXCEPTION 'No more than 5 supporting documents can be attached' USING ERRCODE = '22023';
  END IF;
  FOR v_ev IN SELECT * FROM jsonb_array_elements(_evidence) LOOP
    v_path := COALESCE(v_ev->>'path','');
    IF v_path NOT LIKE _entity_id::text || '/%'
       OR NOT EXISTS (SELECT 1 FROM storage.objects o
                       WHERE o.bucket_id = 'entity-change-evidence' AND o.name = v_path) THEN
      RAISE EXCEPTION 'The supporting document could not be found. Please upload it again.' USING ERRCODE = '22023';
    END IF;
  END LOOP;
  IF _regulatory_request_id IS NOT NULL AND NOT EXISTS (
       SELECT 1 FROM public.regulatory_requests r
        WHERE r.id = _regulatory_request_id AND r.entity_id = _entity_id
          AND r.status NOT IN ('CLOSED','REJECTED','WITHDRAWN')) THEN
    RAISE EXCEPTION 'The selected request is not an open request of this institution' USING ERRCODE = '22023';
  END IF;

  IF _change_kind = 'REGISTERED_ADDRESS' THEN
    v_addr := btrim(COALESCE(v_d->>'address',''));
    IF v_addr = '' THEN RAISE EXCEPTION 'The new registered address is required' USING ERRCODE = '22023'; END IF;
    IF length(v_addr) > 500 THEN
      RAISE EXCEPTION 'The registered address must be 500 characters or fewer' USING ERRCODE = '22023';
    END IF;
    SELECT id INTO v_concept FROM public.data_concepts WHERE code = 'ENTITY.REGISTERED_ADDRESS';
    IF v_concept IS NULL THEN RAISE EXCEPTION 'Registered address is not configured' USING ERRCODE = '22023'; END IF;
    SELECT f.value_text INTO v_cur FROM public.entity_facts f
     WHERE f.entity_id = _entity_id AND f.data_concept_id = v_concept AND f.valid_to IS NULL
     ORDER BY f.valid_from DESC LIMIT 1;
    IF v_cur IS NOT NULL AND lower(btrim(v_cur)) = lower(v_addr) THEN
      RAISE EXCEPTION 'The new address is the same as the current registered address' USING ERRCODE = '22023';
    END IF;
    v_item := jsonb_build_object('change_type','ENTITY_FACT','operation','UPSERT','target_table','entity_facts',
      'data_concept_id', v_concept,
      'current_value', CASE WHEN v_cur IS NULL THEN NULL ELSE jsonb_build_object('value_text', v_cur) END,
      'proposed_value', jsonb_build_object('value_text', v_addr));

  ELSIF _change_kind = 'OWNERSHIP' THEN
    v_name := btrim(COALESCE(v_d->>'owner_name',''));
    v_kind := upper(COALESCE(v_d->>'owner_kind',''));
    IF v_name = '' THEN RAISE EXCEPTION 'The owner name is required' USING ERRCODE = '22023'; END IF;
    IF length(v_name) > 200 THEN RAISE EXCEPTION 'The owner name must be 200 characters or fewer' USING ERRCODE = '22023'; END IF;
    IF v_kind NOT IN ('PERSON','ORGANIZATION') THEN
      RAISE EXCEPTION 'Owner type must be a person or an organisation' USING ERRCODE = '22023';
    END IF;
    IF v_kind = 'PERSON' AND v_name !~ '^[[:alpha:]][[:alpha:] .''-]*$' THEN
      RAISE EXCEPTION 'A person''s name may contain letters, spaces, hyphens, apostrophes and full stops only' USING ERRCODE = '22023';
    END IF;
    v_owned := COALESCE(NULLIF(v_d->>'owned_party_id','')::uuid, v_party);
    IF v_owned <> v_party AND NOT (
         v_owned IN (SELECT public.ownership_upstream_parties(v_party))
         AND EXISTS (SELECT 1 FROM public.parties p WHERE p.id = v_owned AND p.party_kind <> 'PERSON')) THEN
      RAISE EXCEPTION 'The selected company is not a recorded owner of this institution' USING ERRCODE = '22023';
    END IF;
    v_ec := btrim(COALESCE(v_d->>'economic_interest_percentage',''));
    v_vt := btrim(COALESCE(v_d->>'voting_rights_percentage',''));
    IF v_ec !~ '^[0-9]{1,3}(\.[0-9]{1,4})?$' THEN
      RAISE EXCEPTION 'Economic interest must be a number above 0 and up to 100' USING ERRCODE = '22023';
    ELSIF v_ec::numeric <= 0 OR v_ec::numeric > 100 THEN
      RAISE EXCEPTION 'Economic interest must be a number above 0 and up to 100' USING ERRCODE = '22023';
    END IF;
    IF v_vt !~ '^[0-9]{1,3}(\.[0-9]{1,4})?$' THEN
      RAISE EXCEPTION 'Voting rights must be a number from 0 to 100' USING ERRCODE = '22023';
    ELSIF v_vt::numeric > 100 THEN
      RAISE EXCEPTION 'Voting rights must be a number from 0 to 100' USING ERRCODE = '22023';
    END IF;
    SELECT id INTO v_type FROM public.ownership_types WHERE key = 'DIRECT_SHAREHOLDING' AND is_active;
    v_item := jsonb_build_object('change_type','OWNERSHIP','operation','UPSERT','target_table','ownership_interests',
      'current_value', NULL,
      'proposed_value', jsonb_build_object(
        'owner_name', v_name, 'owner_kind', v_kind, 'owned_party_id', v_owned,
        'owned_name', (SELECT display_name FROM public.parties WHERE id = v_owned),
        'ownership_type_id', v_type,
        'economic_interest_percentage', v_ec, 'voting_rights_percentage', v_vt,
        'is_direct', true,
        'is_controller', COALESCE((v_d->>'is_controller')::boolean, false),
        'is_ubo', COALESCE((v_d->>'is_ubo')::boolean, false) AND v_kind = 'PERSON'));
  ELSE
    RAISE EXCEPTION 'Unsupported change type' USING ERRCODE = '22023';
  END IF;

  v_cs := public.entity_change_set_create(_entity_id, jsonb_build_array(v_item),
    CASE WHEN _regulatory_request_id IS NULL THEN 'FORM_SUBMISSION' ELSE 'REGULATORY_REQUEST' END,
    btrim(_summary), _effective_date, NULL, NULL, NULL, _regulatory_request_id);
  v_id := (v_cs->>'change_set_id')::uuid;

  INSERT INTO public.entity_change_set_evidence (change_set_id, storage_path, file_name, uploaded_by)
  SELECT v_id, e->>'path', left(COALESCE(NULLIF(btrim(e->>'name'),''), 'document'), 200), auth.uid()
    FROM jsonb_array_elements(_evidence) e;

  PERFORM public.entity_change_set_transition(v_id, 'submit', NULL);
  SELECT change_set_number INTO v_num FROM public.entity_change_sets WHERE id = v_id;
  RETURN jsonb_build_object('success', true, 'change_set_id', v_id, 'change_set_number', v_num);
END $function$;

CREATE OR REPLACE FUNCTION public.license_case(_license_id uuid, _audience text DEFAULT 'internal'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  l record; ent record; pol jsonb;
  v_internal boolean;
  v_open_conditions int; v_overdue_conditions int;
  v_matter record; v_renewal record;
  v_days numeric; v_sla_state text; v_stage text; v_waiting text;
  v_priority text; v_priority_reason text;
  v_blockers jsonb := '[]'::jsonb; v_next jsonb;
  v_last timestamptz;
  v_owner_id uuid; v_owner_name text; v_team text;
  v_sa_supervisor uuid;
  v_actions jsonb := '[]'::jsonb;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  v_internal := public.is_super_admin(auth.uid()) OR public.has_permission(auth.uid(),'license_management','view');

  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE = '22023'; END IF;

  IF NOT v_internal AND l.holder_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO ent FROM public.licensees WHERE id = public.entity_for_license(l.id) LIMIT 1;
  pol := public.license_lifecycle_policy(l.sector_id, l.sub_sector_id, l.category_id);

  SELECT count(*) FILTER (WHERE status IN ('open','in_progress')),
         count(*) FILTER (WHERE status IN ('open','in_progress') AND due_date < current_date)
    INTO v_open_conditions, v_overdue_conditions
    FROM public.license_conditions WHERE license_id = l.id;

  SELECT * INTO v_matter FROM public.license_lifecycle_matters
   WHERE license_id = l.id AND status = 'open'
   ORDER BY CASE matter_kind WHEN 'revocation' THEN 1 WHEN 'suspension' THEN 2 WHEN 'renewal' THEN 3 ELSE 4 END, opened_at
   LIMIT 1;

  SELECT * INTO v_renewal FROM public.license_renewals
   WHERE license_id = l.id AND status NOT IN ('approved','refused','withdrawn')
   ORDER BY created_at DESC LIMIT 1;

  v_days := CASE WHEN l.valid_until IS NULL THEN NULL
                 ELSE EXTRACT(EPOCH FROM (l.valid_until - now())) / 86400 END;

  v_sla_state := CASE
    WHEN l.status IN ('revoked','surrendered') THEN 'closed'
    WHEN v_days IS NULL THEN 'on_track'
    WHEN v_days < 0 THEN 'breached'
    WHEN v_days <= COALESCE((pol->>'renewal_window_days')::int, 90) THEN 'due_soon'
    ELSE 'on_track' END;

  v_stage := CASE
    WHEN l.status = 'revoked' THEN 'REVOKED'
    WHEN l.status = 'surrendered' THEN 'SURRENDERED'
    WHEN l.status = 'expired' THEN 'EXPIRY_REVIEW'
    WHEN l.status = 'suspended' THEN 'SUSPENDED'
    WHEN v_matter.matter_kind = 'revocation' THEN 'REVOCATION_REVIEW'
    WHEN v_matter.matter_kind = 'suspension' THEN 'SUSPENSION_REVIEW'
    WHEN v_matter.matter_kind = 'surrender' THEN 'SURRENDER_REVIEW'
    WHEN v_matter.matter_kind = 'variation' THEN 'VARIATION'
    WHEN v_renewal.id IS NOT NULL THEN 'RENEWAL'
    WHEN v_sla_state = 'breached' THEN 'EXPIRY_REVIEW'
    WHEN v_sla_state = 'due_soon' THEN 'RENEWAL_DUE'
    WHEN v_open_conditions > 0 THEN 'ACTIVE_WITH_CONDITIONS'
    WHEN l.status = 'active' THEN 'ACTIVE'
    ELSE upper(COALESCE(l.status,'UNKNOWN')) END;

  v_waiting := COALESCE(
    CASE WHEN v_renewal.status = 'information_requested' THEN 'entity' END,
    v_matter.waiting_on,
    CASE WHEN v_open_conditions > 0 THEN 'entity' ELSE 'regulator' END);

  IF l.status IN ('revoked','surrendered') THEN
    v_priority := 'low'; v_priority_reason := 'Licence closed';
  ELSIF l.status = 'suspended' OR v_matter.matter_kind IN ('revocation','suspension') THEN
    v_priority := 'critical'; v_priority_reason := 'Adverse lifecycle action in progress';
  ELSIF v_sla_state = 'breached' OR v_overdue_conditions > 0 THEN
    v_priority := 'high'; v_priority_reason := CASE WHEN v_sla_state = 'breached' THEN 'Licence past expiry' ELSE 'Overdue licence conditions' END;
  ELSIF v_sla_state = 'due_soon' THEN
    v_priority := 'medium'; v_priority_reason := 'Renewal window open';
  ELSE
    v_priority := 'low'; v_priority_reason := 'No open lifecycle matter';
  END IF;

  IF v_overdue_conditions > 0 THEN
    v_blockers := v_blockers || jsonb_build_object('key','overdue_conditions','label', v_overdue_conditions || ' overdue condition(s)','href','/licenses/' || l.id || '?tab=conditions');
  END IF;
  IF v_sla_state = 'breached' AND l.status = 'active' THEN
    v_blockers := v_blockers || jsonb_build_object('key','past_expiry','label','Licence term has elapsed','href','/licenses/' || l.id || '?tab=renewal');
  END IF;

  v_next := CASE
    WHEN l.status IN ('revoked','surrendered') THEN NULL
    WHEN v_renewal.id IS NOT NULL AND v_renewal.status = 'information_requested'
      THEN jsonb_build_object('key','AWAIT_RENEWAL_INFORMATION','label','Awaiting renewal information','href','/licenses/' || l.id || '?tab=renewal','permission','license_management.view')
    WHEN v_renewal.id IS NOT NULL
      THEN jsonb_build_object('key','APPROVE_RENEWAL','label','Decide renewal','href','/licenses/' || l.id || '?tab=renewal','permission','license_management.approve')
    WHEN v_matter.matter_kind = 'suspension'
      THEN jsonb_build_object('key','SUSPEND','label','Conclude suspension review','href','/licenses/' || l.id || '?tab=adverse','permission','license_management.manage_license_actions')
    WHEN v_matter.matter_kind = 'revocation'
      THEN jsonb_build_object('key','REVOKE','label','Conclude revocation review','href','/licenses/' || l.id || '?tab=adverse','permission','license_management.manage_license_actions')
    WHEN v_matter.matter_kind = 'surrender'
      THEN jsonb_build_object('key','ACCEPT_SURRENDER','label','Decide surrender','href','/licenses/' || l.id || '?tab=adverse','permission','license_management.manage_license_actions')
    WHEN l.status = 'suspended'
      THEN jsonb_build_object('key','REINSTATE','label','Consider reinstatement','href','/licenses/' || l.id || '?tab=adverse','permission','license_management.manage_license_actions')
    WHEN v_sla_state = 'breached' AND l.status = 'active'
      THEN jsonb_build_object('key','MARK_EXPIRED','label','Complete expiry review','href','/licenses/' || l.id || '?tab=renewal','permission','license_management.manage_license_actions')
    WHEN v_sla_state = 'due_soon'
      THEN jsonb_build_object('key','START_RENEWAL','label','Start renewal','href','/licenses/' || l.id || '?tab=renewal','permission','license_management.workflow_action')
    WHEN v_overdue_conditions > 0
      THEN jsonb_build_object('key','REVIEW_CONDITIONS','label','Review overdue conditions','href','/licenses/' || l.id || '?tab=conditions','permission','license_management.manage_conditions')
    ELSE NULL END;

  SELECT max(created_at) INTO v_last FROM public.license_actions WHERE license_id = l.id;

  -- owner / team resolution (honest nulls when team-owned only)
  v_owner_id := COALESCE(ent.regulator_officer_id, ent.assigned_supervisor_id);
  SELECT sa.supervisor_id, sa.supervisor_name, sa.team
    INTO v_sa_supervisor, v_owner_name, v_team
    FROM public.entity_supervision_assignments sa
   WHERE ent.id IS NOT NULL AND sa.entity_id = ent.id
     AND COALESCE(sa.status,'active') = 'active'
   ORDER BY sa.effective_from DESC NULLS LAST LIMIT 1;
  IF v_owner_id IS NULL THEN v_owner_id := v_sa_supervisor; END IF;
  IF v_owner_id IS NOT NULL AND (v_owner_name IS NULL OR v_sa_supervisor IS DISTINCT FROM v_owner_id) THEN
    SELECT p.full_name INTO v_owner_name FROM public.profiles p WHERE p.id = v_owner_id;
  END IF;

  IF v_internal THEN
    v_actions := public.license_lifecycle_available_actions(l.id);
  END IF;

  RETURN jsonb_build_object(
    'header', jsonb_build_object(
      'license_id', l.id,
      'reference', l.license_number,
      'subject', COALESCE(ent.name, l.license_type),
      'entity_id', ent.id,
      'case_type', l.license_type,
      'stage', v_stage,
      'status', l.status,
      'pending_status', l.pending_status,
      'pending_status_effective_date', l.pending_status_effective_date,
      'owner_id', v_owner_id,
      'owner_name', v_owner_name,
      'team', v_team,
      'priority', v_priority,
      'priority_reason', v_priority_reason,
      'sla_due_at', l.valid_until,
      'sla_state', v_sla_state,
      'waiting_on', v_waiting,
      'blockers', v_blockers,
      'next_action', v_next,
      'available_actions', v_actions,
      'last_activity_at', COALESCE(v_last, l.updated_at, l.created_at),
      'issued_at', l.issued_at,
      'valid_from', l.valid_from,
      'valid_until', l.valid_until,
      'application_id', l.application_id,
      'sector_id', l.sector_id,
      'sub_sector_id', l.sub_sector_id,
      'category_id', l.category_id
    ),
    'policy', pol,
    'available_actions', v_actions,
    'counts', jsonb_build_object('open_conditions', v_open_conditions, 'overdue_conditions', v_overdue_conditions),
    'open_matter', CASE WHEN v_matter.id IS NULL THEN NULL ELSE to_jsonb(v_matter) END,
    'matters', COALESCE((SELECT jsonb_agg(to_jsonb(m) ORDER BY m.opened_at DESC) FROM public.license_lifecycle_matters m WHERE m.license_id = l.id), '[]'::jsonb),
    'renewals', COALESCE((SELECT jsonb_agg(to_jsonb(r) ORDER BY r.created_at DESC) FROM public.license_renewals r WHERE r.license_id = l.id), '[]'::jsonb),
    'conditions', COALESCE((SELECT jsonb_agg(to_jsonb(c) ORDER BY c.due_date NULLS LAST) FROM public.license_conditions c WHERE c.license_id = l.id), '[]'::jsonb),
    'history', CASE WHEN v_internal THEN COALESCE((SELECT jsonb_agg(to_jsonb(a) ORDER BY a.created_at DESC) FROM public.license_actions a WHERE a.license_id = l.id), '[]'::jsonb) ELSE '[]'::jsonb END,
    'appeals', COALESCE((SELECT jsonb_agg(jsonb_build_object('id',ap.id,'reference',ap.appeal_reference,'status',ap.status,'filed_at',ap.filed_at,'decision',ap.decision) ORDER BY ap.filed_at DESC) FROM public.license_appeals ap WHERE ap.license_id = l.id), '[]'::jsonb),
    'enforcement', CASE WHEN ent.id IS NULL THEN '[]'::jsonb ELSE COALESCE((SELECT jsonb_agg(jsonb_build_object('id',e.id,'case_number',e.case_number,'status',e.status,'stage',e.stage,'source_kind',e.source_kind) ORDER BY e.created_at DESC) FROM public.enforcement_actions e WHERE e.entity_id = ent.id), '[]'::jsonb) END,
    'audience', CASE WHEN v_internal THEN 'internal' ELSE 'external' END
  );
END $function$;

CREATE OR REPLACE FUNCTION public.license_adverse_matter_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  can_view boolean;
  v_matters jsonb := '[]'::jsonb;
  v_actions jsonb := '[]'::jsonb;
  m record; tl jsonb; n record; rp record; d record; pre jsonb; cfg jsonb;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  IF uid IS NULL THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
  can_view := public.is_super_admin(uid)
           OR public.has_permission(uid,'license_management','view')
           OR EXISTS (SELECT 1 FROM public.licenses l WHERE l.id=_license_id AND l.holder_id=uid);
  IF NOT can_view THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  FOR m IN
    SELECT * FROM public.license_lifecycle_matters
     WHERE license_id = _license_id
       AND matter_kind IN ('suspension','revocation','reinstatement','surrender','expiry')
     ORDER BY (status='open') DESC, opened_at DESC
  LOOP
    cfg := public.license_lifecycle_config_resolve(_license_id, m.matter_kind);
    pre := CASE WHEN m.status='open' THEN public.license_matter_prerequisites(m.id) ELSE '[]'::jsonb END;

    tl := jsonb_build_array(jsonb_build_object(
      'key','matter_opened','label','Matter opened','at', m.opened_at,
      'detail', COALESCE(m.reason, m.title),
      'actor', (SELECT full_name FROM public.profiles p WHERE p.id = m.opened_by),
      'state','done'));

    FOR n IN SELECT * FROM public.license_matter_notices WHERE matter_id=m.id ORDER BY issued_at LOOP
      tl := tl || jsonb_build_array(
        jsonb_build_object('key','notice','label','Notice issued — ' || COALESCE(n.notice_reference,'unreferenced'),
          'at', n.issued_at, 'detail', n.subject,
          'actor', (SELECT full_name FROM public.profiles p WHERE p.id = n.issued_by), 'state','done',
          'meta', jsonb_build_object('delivery_channel', n.delivery_channel,
                                     'representation_deadline', n.representation_deadline,
                                     'legal_basis', n.legal_basis)),
        jsonb_build_object('key','notice_delivery','label','Delivery evidence',
          'at', n.delivery_confirmed_at, 'detail',
          CASE WHEN n.delivery_confirmed_at IS NOT NULL
               THEN 'Delivery confirmed via ' || COALESCE(n.delivery_channel,'unknown channel')
               ELSE 'Delivery not yet confirmed' END,
          'state', CASE WHEN n.delivery_confirmed_at IS NOT NULL THEN 'done' ELSE 'pending' END,
          'meta', jsonb_build_object('evidence', n.delivery_evidence)),
        jsonb_build_object('key','representation_window','label','Representation period',
          'at', n.representation_deadline,
          'detail', CASE WHEN n.representation_deadline IS NULL THEN 'No representation period configured'
                         WHEN n.representation_deadline > now() THEN 'Open until ' || to_char(n.representation_deadline,'DD Mon YYYY')
                         ELSE 'Closed ' || to_char(n.representation_deadline,'DD Mon YYYY') END,
          'state', CASE WHEN n.representation_deadline IS NULL THEN 'skipped'
                        WHEN n.representation_deadline > now() THEN 'current' ELSE 'done' END));
    END LOOP;

    FOR rp IN SELECT * FROM public.license_matter_representations WHERE matter_id=m.id ORDER BY received_at LOOP
      tl := tl || jsonb_build_array(jsonb_build_object(
        'key', CASE WHEN rp.is_waiver THEN 'representation_waived' ELSE 'representation_received' END,
        'label', CASE WHEN rp.is_waiver THEN 'Representation period waived' ELSE 'Representation received' END,
        'at', rp.received_at,
        'detail', COALESCE(rp.summary, rp.waiver_reason),
        'actor', COALESCE(rp.submitter_name, (SELECT full_name FROM public.profiles p WHERE p.id = rp.recorded_by)),
        'state','done',
        'meta', jsonb_build_object('received_via', rp.received_via, 'is_late', rp.is_late,
                                   'documents', rp.documents)));
    END LOOP;

    tl := tl || jsonb_build_array(jsonb_build_object(
      'key','evidence_review','label','Evidence review',
      'at', COALESCE(m.metadata->'complete_evidence_review'->>'at',
                     m.metadata->'complete_surrender_review'->>'at',
                     m.metadata->'complete_reinstatement_verification'->>'at'),
      'detail', COALESCE(m.metadata->'complete_evidence_review'->>'note',
                         m.metadata->'complete_surrender_review'->>'note',
                         m.metadata->'complete_reinstatement_verification'->>'note'),
      'state', CASE WHEN m.stage IN ('DECISION_READY','DECIDED','CLOSED') THEN 'done'
                    WHEN m.stage IN ('EVIDENCE_REVIEW','VERIFICATION','SURRENDER_REVIEW','EXPIRY_REVIEW') THEN 'current'
                    ELSE 'pending' END));

    FOR d IN SELECT * FROM public.license_decisions WHERE matter_id=m.id ORDER BY decided_at LOOP
      tl := tl || jsonb_build_array(
        jsonb_build_object('key','decision','label','Decision — ' || d.decision_reference,
          'at', d.decided_at, 'detail', d.rationale,
          'actor', (SELECT full_name FROM public.profiles p WHERE p.id = d.actor_id), 'state','done',
          'meta', jsonb_build_object('decision', d.decision, 'authority', d.authority,
                                     'from_status', d.from_status, 'to_status', d.to_status,
                                     'legal_basis', d.legal_basis)),
        jsonb_build_object('key','effective','label','Effective date', 'at', d.effective_date,
          'detail', NULL, 'state', CASE WHEN d.effective_date IS NULL THEN 'skipped'
                                       WHEN d.effective_date > current_date THEN 'pending' ELSE 'done' END),
        jsonb_build_object('key','appeal','label','Appeal rights',
          'at', d.appeal_deadline,
          'detail', CASE WHEN NOT d.appealable THEN 'Decision is not appealable'
                         ELSE 'Appealable until ' || to_char(d.appeal_deadline,'DD Mon YYYY') END,
          'state', CASE WHEN NOT d.appealable THEN 'skipped'
                        WHEN d.appeal_deadline > now() THEN 'current' ELSE 'done' END));
    END LOOP;

    tl := tl || jsonb_build_array(jsonb_build_object(
      'key','closure','label','Matter closed', 'at', m.closed_at,
      'detail', CASE WHEN m.closed_at IS NULL THEN 'Matter is open' ELSE m.decision END,
      'actor', (SELECT full_name FROM public.profiles p WHERE p.id = m.closed_by),
      'state', CASE WHEN m.closed_at IS NULL THEN 'pending' ELSE 'done' END));

    v_matters := v_matters || jsonb_build_array(jsonb_build_object(
      'id', m.id, 'matter_reference', m.matter_reference, 'matter_kind', m.matter_kind,
      'title', m.title, 'stage', m.stage, 'status', m.status,
      'source_kind', m.source_kind, 'source_reference', m.source_reference, 'source_id', m.source_id,
      'legal_basis', m.legal_basis, 'reason', m.reason,
      'owner_user_id', m.owner_user_id,
      'owner_name', (SELECT full_name FROM public.profiles p WHERE p.id = m.owner_user_id),
      'team', m.team, 'sla_due_at', m.sla_due_at, 'due_at', m.due_at,
      'sla_state', CASE WHEN m.status <> 'open' THEN 'closed'
                        WHEN m.sla_due_at IS NULL THEN 'none'
                        WHEN m.sla_due_at < now() THEN 'breached'
                        WHEN m.sla_due_at < now() + interval '3 days' THEN 'at_risk'
                        ELSE 'on_track' END,
      'waiting_on', m.waiting_on, 'opened_at', m.opened_at, 'closed_at', m.closed_at,
      'effective_date', m.effective_date, 'related_matter_id', m.related_matter_id,
      'related_matter_reference', (SELECT x.matter_reference FROM public.license_lifecycle_matters x WHERE x.id = m.related_matter_id),
      'blockers', pre,
      'config', cfg,
      'timeline', tl,
      'notices', COALESCE((SELECT jsonb_agg(to_jsonb(n2) ORDER BY n2.issued_at)
                             FROM public.license_matter_notices n2 WHERE n2.matter_id=m.id), '[]'::jsonb),
      'representations', COALESCE((SELECT jsonb_agg(to_jsonb(r2) ORDER BY r2.received_at)
                             FROM public.license_matter_representations r2 WHERE r2.matter_id=m.id), '[]'::jsonb),
      'decisions', COALESCE((SELECT jsonb_agg(to_jsonb(d2) ORDER BY d2.decided_at)
                             FROM public.license_decisions d2 WHERE d2.matter_id=m.id), '[]'::jsonb)
    ));
  END LOOP;

  SELECT COALESCE(jsonb_agg(a || jsonb_build_object('input_requirements',
            public.license_action_input_requirements(_license_id, a->>'key', a->>'matter_kind'))), '[]'::jsonb)
    INTO v_actions
    FROM jsonb_array_elements(public.license_lifecycle_available_actions(_license_id)) a;

  RETURN jsonb_build_object(
    'license_id', _license_id,
    'matters', v_matters,
    'actions', v_actions,
    'decisions', COALESCE((SELECT jsonb_agg(to_jsonb(d3) ORDER BY d3.decided_at DESC)
                             FROM public.license_decisions d3 WHERE d3.license_id=_license_id), '[]'::jsonb),
    'generated_at', now());
END $function$;

CREATE OR REPLACE FUNCTION public.license_adverse_matters(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE l record; res jsonb;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(),'license_management','view')
          OR l.holder_id = auth.uid()) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501';
  END IF;

  SELECT COALESCE(jsonb_agg(x ORDER BY x->>'opened_at' DESC), '[]'::jsonb) INTO res
  FROM (
    SELECT jsonb_build_object(
      'matter_id', m.id, 'matter_reference', m.matter_reference, 'matter_kind', m.matter_kind,
      'stage', m.stage, 'status', m.status, 'title', m.title, 'reason', m.reason,
      'legal_basis', m.legal_basis, 'source_kind', m.source_kind, 'source_id', m.source_id,
      'source_reference', m.source_reference, 'related_matter_id', m.related_matter_id,
      'waiting_on', m.waiting_on, 'owner_user_id', m.owner_user_id, 'team', m.team,
      'sla_due_at', COALESCE(m.sla_due_at, m.due_at), 'opened_at', m.opened_at, 'opened_by', m.opened_by,
      'closed_at', m.closed_at, 'decision', m.decision, 'effective_date', m.effective_date,
      'prerequisites', public.license_matter_prerequisites(m.id),
      'notices', COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
          'id', n.id, 'notice_kind', n.notice_kind, 'notice_reference', n.notice_reference,
          'subject', n.subject, 'body', n.body, 'legal_basis', n.legal_basis, 'issued_at', n.issued_at,
          'issued_by', n.issued_by, 'representation_deadline', n.representation_deadline,
          'delivery_channel', n.delivery_channel, 'delivery_evidence', n.delivery_evidence,
          'delivery_confirmed_at', n.delivery_confirmed_at,
          'correspondence_thread_id', n.correspondence_thread_id) ORDER BY n.issued_at DESC)
        FROM public.license_matter_notices n WHERE n.matter_id = m.id), '[]'::jsonb),
      'representations', COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
          'id', r.id, 'received_at', r.received_at, 'received_via', r.received_via,
          'submitter_name', r.submitter_name, 'summary', r.summary, 'documents', r.documents,
          'is_late', r.is_late, 'is_waiver', r.is_waiver, 'waiver_reason', r.waiver_reason)
          ORDER BY r.received_at DESC)
        FROM public.license_matter_representations r WHERE r.matter_id = m.id), '[]'::jsonb),
      'decision_record', (
        SELECT jsonb_build_object(
          'decision_id', d.id, 'decision_reference', d.decision_reference,
          'decision_type', d.decision_type, 'decision', d.decision, 'authority', d.authority,
          'actor_id', d.actor_id, 'decided_at', d.decided_at, 'effective_date', d.effective_date,
          'rationale', d.rationale, 'legal_basis', d.legal_basis,
          'artifact_reference', d.artifact_reference, 'appealable', d.appealable,
          'appeal_deadline', d.appeal_deadline, 'matter_id', d.matter_id)
        FROM public.license_decisions d WHERE d.matter_id = m.id
        ORDER BY d.decided_at DESC LIMIT 1)
    ) AS x
    FROM public.license_lifecycle_matters m
    WHERE m.license_id = l.id
      AND m.matter_kind IN ('suspension','revocation','reinstatement','surrender','expiry')
  ) s;

  RETURN res;
END $function$;

CREATE OR REPLACE FUNCTION public.license_fee_assess(_license_id uuid, _matter_id uuid, _matter_kind text, _action_key text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); f jsonb; created int := 0;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  FOR f IN SELECT value FROM jsonb_array_elements(public.license_fee_resolve(_license_id, _matter_kind, _action_key)) LOOP
    IF EXISTS (SELECT 1 FROM public.license_fee_assessments a
                WHERE a.license_id = _license_id
                  AND a.matter_id IS NOT DISTINCT FROM _matter_id
                  AND COALESCE(a.fee_type_code,'') = COALESCE(f->>'fee_type_code','')
                  AND a.status <> 'void') THEN CONTINUE; END IF;
    INSERT INTO public.license_fee_assessments(
      license_id, matter_id, binding_id, matter_kind, fee_type_code, description, amount, currency,
      blocking, payment_verification_required, due_date, binding_snapshot, assessed_by)
    VALUES (_license_id, _matter_id, (f->>'binding_id')::uuid, _matter_kind, f->>'fee_type_code',
      f->>'description', COALESCE((f->>'amount')::numeric,0), COALESCE(f->>'currency',public.monetary_base_currency()),
      COALESCE((f->>'blocking')::boolean,true), COALESCE((f->>'payment_verification_required')::boolean,true),
      current_date + COALESCE((f->>'due_days')::int,30), f, uid);
    created := created + 1;
  END LOOP;
  RETURN jsonb_build_object('assessed', created);
END $function$;

CREATE OR REPLACE FUNCTION public.license_related_cases(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); l record;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  IF uid IS NULL OR NOT public.is_internal_staff_user(uid) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;

  RETURN jsonb_build_object(
    'originating_application', (
      SELECT jsonb_build_object('id', a.id, 'status', a.status, 'created_at', a.created_at,
                                'href', '/applications/' || a.id)
        FROM public.applications a WHERE a.id = l.application_id AND public.application_within_responsibility(uid,a.id)),
    'lifecycle_matters', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'matter_kind', m.matter_kind,
              'stage', m.stage, 'status', m.status, 'source_kind', m.source_kind,
              'created_at', m.created_at) ORDER BY m.created_at DESC), '[]'::jsonb)
        FROM public.license_lifecycle_matters m WHERE m.license_id = l.id),
    'conditions', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'status', c.status,
              'description', LEFT(COALESCE(c.description,''), 160)) ORDER BY c.created_at DESC), '[]'::jsonb)
        FROM public.license_conditions c WHERE c.license_id = l.id),
    'fp_roles', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', r.id, 'person_id', r.individual_id,
              'href', '/fpa/individuals/' || r.individual_id) ORDER BY r.created_at DESC), '[]'::jsonb)
        FROM public.fp_individual_roles r WHERE r.license_id = l.id),
    'fp_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', ap.id, 'status', ap.status) ORDER BY ap.created_at DESC), '[]'::jsonb)
        FROM public.fp_appeals ap WHERE ap.license_id = l.id),
    'supervisory_plans', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', sp.id, 'status', sp.status) ORDER BY sp.created_at DESC), '[]'::jsonb)
        FROM public.supervisory_plans sp WHERE sp.license_id = l.id),
    'enforcement', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'case_number', e.case_number,
              'status', e.status, 'href', '/enforcement/' || e.id) ORDER BY e.created_at DESC), '[]'::jsonb)
        FROM public.enforcement_actions e
       WHERE e.source_type = 'license' AND e.source_id = l.id),
    'decision_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', da.id, 'status', da.status) ORDER BY da.created_at DESC), '[]'::jsonb)
        FROM public.license_decision_appeals da
        JOIN public.license_decisions d ON d.id = da.decision_id
       WHERE d.license_id = l.id),
    'correspondence', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', t.id, 'subject', t.subject,
              'status', t.status, 'thread_type', t.thread_type, 'created_at', t.created_at,
              'href', '/correspondence/' || t.id) ORDER BY t.created_at DESC), '[]'::jsonb)
        FROM public.correspondence_threads t
       WHERE t.source_type = 'license' AND t.source_id = l.id));
END $function$;

CREATE OR REPLACE FUNCTION public.license_lifecycle_available_actions(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  l record; pol jsonb; m record; r record; am record;
  v_open_conditions int; v_overdue_conditions int;
  v_days numeric; v_expired boolean;
  out_actions jsonb := '[]'::jsonb;
  can_workflow boolean; can_approve boolean; can_adverse boolean; can_conditions boolean;
  cfg jsonb; pre jsonb; pre_progress jsonb; v_notice record;
  v_kind_label text; v_decide_key text; v_decide_label text;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;
  IF uid IS NULL THEN RETURN '[]'::jsonb; END IF;

  can_workflow   := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','workflow_action');
  can_approve    := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','approve');
  can_adverse    := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','manage_license_actions');
  can_conditions := public.is_super_admin(uid) OR public.has_permission(uid,'license_management','manage_conditions');
  IF NOT (can_workflow OR can_approve OR can_adverse OR can_conditions) THEN RETURN '[]'::jsonb; END IF;

  pol := public.license_lifecycle_policy(l.sector_id, l.sub_sector_id, l.category_id);

  SELECT count(*) FILTER (WHERE status IN ('open','in_progress','evidence_due')),
         count(*) FILTER (WHERE status IN ('open','in_progress','evidence_due') AND due_date < current_date)
    INTO v_open_conditions, v_overdue_conditions
    FROM public.license_conditions WHERE license_id = l.id;

  SELECT * INTO m FROM public.license_lifecycle_matters
   WHERE license_id = l.id AND status = 'open'
   ORDER BY CASE matter_kind WHEN 'revocation' THEN 1 WHEN 'suspension' THEN 2 WHEN 'renewal' THEN 3 ELSE 4 END, opened_at
   LIMIT 1;

  SELECT * INTO r FROM public.license_renewals
   WHERE license_id = l.id AND status NOT IN ('approved','refused','withdrawn')
   ORDER BY created_at DESC LIMIT 1;

  v_days := CASE WHEN l.valid_until IS NULL THEN NULL ELSE EXTRACT(EPOCH FROM (l.valid_until - now()))/86400 END;
  v_expired := v_days IS NOT NULL AND v_days < 0;

  IF l.status IN ('revoked','surrendered') THEN RETURN '[]'::jsonb; END IF;

  -- ---------------- renewal -----------------------------------------
  IF r.id IS NOT NULL THEN
    IF can_workflow AND r.status <> 'information_requested' THEN
      out_actions := out_actions || jsonb_build_array(jsonb_build_object(
        'key','REQUEST_RENEWAL_INFORMATION','label','Request renewal information',
        'permission','license_management.workflow_action','adverse',false,'requires_reason',true,
        'blockers','[]'::jsonb,'section','renewal'));
    END IF;
    IF can_approve THEN
      out_actions := out_actions || jsonb_build_array(
        jsonb_build_object('key','APPROVE_RENEWAL','label','Approve renewal',
          'permission','license_management.approve','adverse',false,'requires_reason',false,
          'blockers', CASE WHEN v_overdue_conditions > 0
                           THEN jsonb_build_array(jsonb_build_object('key','overdue_conditions',
                                'label', v_overdue_conditions || ' overdue condition(s) outstanding',
                                'href','/licenses/' || l.id || '?tab=conditions'))
                           ELSE '[]'::jsonb END,
          'section','renewal'),
        jsonb_build_object('key','REFUSE_RENEWAL','label','Refuse renewal',
          'permission','license_management.approve','adverse',true,'requires_reason',true,
          'blockers','[]'::jsonb,'section','renewal'));
    END IF;
  ELSIF can_workflow AND l.status IN ('active','restricted','expired') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','START_RENEWAL','label','Start renewal',
      'permission','license_management.workflow_action','adverse',false,'requires_reason',false,
      'blockers','[]'::jsonb,'section','renewal'));
  END IF;

  -- ---------------- variation ---------------------------------------
  IF m.matter_kind = 'variation' THEN
    IF can_approve THEN
      out_actions := out_actions || jsonb_build_array(jsonb_build_object(
        'key','APPROVE_VARIATION','label','Approve variation',
        'permission','license_management.approve','adverse',false,'requires_reason',false,
        'blockers','[]'::jsonb,'section','variation'));
    END IF;
  ELSIF can_workflow AND l.status = 'active' THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','APPLY_VARIATION','label','Open variation matter',
      'permission','license_management.workflow_action','adverse',false,'requires_reason',false,
      'blockers','[]'::jsonb,'section','variation'));
  END IF;

  -- ============ A.9–A.13 adverse lifecycle, stage driven =============
  FOR am IN
    SELECT * FROM public.license_lifecycle_matters
     WHERE license_id = l.id AND status = 'open'
       AND matter_kind IN ('suspension','revocation','reinstatement','surrender','expiry')
     ORDER BY opened_at
  LOOP
    IF NOT can_adverse THEN CONTINUE; END IF;
    cfg := public.license_lifecycle_config_resolve(l.id, am.matter_kind);
    pre := public.license_matter_prerequisites(am.id);
    pre_progress := COALESCE((SELECT jsonb_agg(b) FROM jsonb_array_elements(pre) b
                               WHERE b->>'key' NOT IN ('NOTICE_NOT_ISSUED','REPRESENTATION_WINDOW_OPEN',
                                                       'EVIDENCE_REVIEW_INCOMPLETE','VERIFICATION_INCOMPLETE',
                                                       'SURRENDER_REVIEW_INCOMPLETE','MAKER_CHECKER',
                                                       'DECISION_AUTHORITY','LEGAL_BASIS')), '[]'::jsonb);
    v_kind_label := replace(initcap(am.matter_kind),'_',' ');

    SELECT * INTO v_notice FROM public.license_matter_notices
     WHERE matter_id = am.id AND notice_kind='proposed_action' ORDER BY issued_at DESC LIMIT 1;

    -- Every open adverse matter can be concluded without adverse action.
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','CLOSE_MATTER_NO_ACTION','label','Close matter — no further action',
      'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse','matter_id', am.id, 'matter_kind', am.matter_kind,
      'stage', am.stage));

    IF am.matter_kind IN ('suspension','revocation') THEN
      v_decide_key := CASE am.matter_kind WHEN 'suspension' THEN 'SUSPEND' ELSE 'REVOKE' END;
      v_decide_label := CASE am.matter_kind WHEN 'suspension' THEN 'Suspend licence' ELSE 'Revoke licence' END;

      IF am.stage = 'OPEN' AND COALESCE((cfg->>'notice_required')::boolean,true) THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','ISSUE_NOTICE','label','Issue notice of proposed ' || lower(am.matter_kind),
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,
          'stage', am.stage));
      ELSIF am.stage IN ('NOTICE_OF_PROPOSED_ACTION','REPRESENTATION_WINDOW') THEN
        out_actions := out_actions || jsonb_build_array(
          jsonb_build_object('key','RECORD_REPRESENTATION','label','Record representation received',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',false,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage),
          jsonb_build_object('key','CLOSE_REPRESENTATION_WINDOW','label','Close representation period',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',false,
            'blockers', CASE WHEN v_notice.representation_deadline IS NOT NULL
                              AND v_notice.representation_deadline > now()
                              AND NOT EXISTS (SELECT 1 FROM public.license_matter_representations x WHERE x.matter_id = am.id)
                         THEN jsonb_build_array(jsonb_build_object('key','REPRESENTATION_WINDOW_OPEN',
                              'label','Representation period closes ' || to_char(v_notice.representation_deadline,'DD Mon YYYY'),
                              'href','/licenses/' || l.id || '?tab=adverse'))
                         ELSE '[]'::jsonb END,
            'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        IF COALESCE((cfg->>'representation_waiver_allowed')::boolean,true) THEN
          out_actions := out_actions || jsonb_build_array(jsonb_build_object(
            'key','WAIVE_REPRESENTATION_PERIOD','label','Record waiver of representation period',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        END IF;
      ELSIF am.stage = 'EVIDENCE_REVIEW' OR (am.stage = 'OPEN' AND NOT COALESCE((cfg->>'notice_required')::boolean,true)) THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','COMPLETE_EVIDENCE_REVIEW','label','Conclude evidence review',
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers', pre_progress,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        IF COALESCE((cfg->>'late_representation_allowed')::boolean,true) THEN
          out_actions := out_actions || jsonb_build_array(jsonb_build_object(
            'key','RECORD_REPRESENTATION','label','Record late representation',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',false,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
        END IF;
      ELSIF am.stage = 'DECISION_READY' THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key', v_decide_key,'label', v_decide_label,
          'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
          'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      END IF;

    ELSIF am.matter_kind = 'reinstatement' THEN
      IF am.stage IN ('OPEN','VERIFICATION') THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','COMPLETE_REINSTATEMENT_VERIFICATION','label','Complete reinstatement verification',
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers', pre_progress,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      ELSIF am.stage = 'DECISION_READY' THEN
        out_actions := out_actions || jsonb_build_array(
          jsonb_build_object('key','REINSTATE','label','Reinstate licence',
            'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
            'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage),
          jsonb_build_object('key','REFUSE_REINSTATEMENT','label','Refuse reinstatement',
            'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      END IF;

    ELSIF am.matter_kind = 'surrender' THEN
      IF am.stage IN ('OPEN','SURRENDER_REVIEW') THEN
        out_actions := out_actions || jsonb_build_array(jsonb_build_object(
          'key','COMPLETE_SURRENDER_REVIEW','label','Conclude surrender review',
          'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
          'blockers', pre_progress,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      ELSIF am.stage = 'DECISION_READY' THEN
        out_actions := out_actions || jsonb_build_array(
          jsonb_build_object('key','ACCEPT_SURRENDER','label','Accept surrender',
            'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
            'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage),
          jsonb_build_object('key','REFUSE_SURRENDER','label','Refuse surrender',
            'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
            'blockers','[]'::jsonb,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
      END IF;

    ELSIF am.matter_kind = 'expiry' THEN
      out_actions := out_actions || jsonb_build_array(jsonb_build_object(
        'key','MARK_EXPIRED','label','Confirm lapse (mark expired)',
        'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
        'blockers', pre,'section','adverse','matter_id', am.id,'matter_kind', am.matter_kind,'stage', am.stage));
    END IF;
  END LOOP;

  -- ---------------- entry points (no open matter of that kind) -------
  IF can_adverse AND l.status IN ('active','restricted')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='suspension') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_SUSPENSION','label','Begin suspension review',
      'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_adverse AND l.status IN ('active','restricted','suspended')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='revocation') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_REVOCATION','label','Begin revocation review',
      'permission','license_management.manage_license_actions','adverse',true,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_adverse AND l.status = 'suspended'
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='reinstatement') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_REINSTATEMENT','label','Begin reinstatement review',
      'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_workflow AND l.status IN ('active','restricted','suspended')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='surrender') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_SURRENDER','label','Open surrender matter',
      'permission','license_management.workflow_action','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  IF can_adverse AND v_expired AND l.status IN ('active','restricted')
     AND NOT EXISTS (SELECT 1 FROM public.license_lifecycle_matters x
                      WHERE x.license_id=l.id AND x.status='open' AND x.matter_kind='expiry') THEN
    out_actions := out_actions || jsonb_build_array(jsonb_build_object(
      'key','BEGIN_EXPIRY_REVIEW','label','Open expiry review',
      'permission','license_management.manage_license_actions','adverse',false,'requires_reason',true,
      'blockers','[]'::jsonb,'section','adverse'));
  END IF;

  RETURN out_actions;
END
$function$;

CREATE OR REPLACE FUNCTION public.license_condition_create(_license_id uuid, _category text, _description text, _application_id uuid DEFAULT NULL::uuid, _due_date date DEFAULT NULL::date, _monitoring_owner text DEFAULT NULL::text, _notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); _row record;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  PERFORM public.enforce_permission('license_management','manage_conditions');
  IF _description IS NULL OR length(btrim(_description)) < 5 THEN
    RAISE EXCEPTION 'condition description is required' USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.licenses WHERE id = _license_id) THEN
    RAISE EXCEPTION 'license not found' USING ERRCODE='22023';
  END IF;
  INSERT INTO public.license_conditions (license_id, application_id, category, description,
    due_date, monitoring_owner, notes, status, created_by)
  VALUES (_license_id, _application_id, COALESCE(NULLIF(btrim(_category),''),'other'),
          btrim(_description), _due_date, NULLIF(btrim(_monitoring_owner),''),
          NULLIF(btrim(_notes),''), 'open', _uid)
  RETURNING * INTO _row;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (_uid,'license.condition.created','license_condition',_row.id,
          jsonb_build_object('license_id',_license_id,'after',to_jsonb(_row)));
  RETURN to_jsonb(_row);
END; $function$;

CREATE OR REPLACE FUNCTION public.license_lifecycle_action(_license_id uuid, _action_key text, _payload jsonb DEFAULT '{}'::jsonb, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  l record; pol jsonb; cfg jsonb; m record; r record; am record; v_notice record;
  new_status text; old_status text;
  adverse boolean;
  v_matter_id uuid; v_renewal_id uuid; v_close_matter uuid; v_decision_id uuid;
  v_new_until timestamptz; v_deadline timestamptz;
  v_avail jsonb; v_offer jsonb;
  v_prev_term record; v_term_id uuid; v_term_no int;
  v_kind text; v_ent uuid; v_effective date; v_legal text;
  v_pending_status text;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  IF uid IS NULL THEN RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  SELECT * INTO l FROM public.licenses WHERE id = _license_id FOR UPDATE;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;
  old_status := l.status;
  pol := public.license_lifecycle_policy(l.sector_id, l.sub_sector_id, l.category_id);
  cfg := public.license_lifecycle_config_resolve(l.id, 'renewal');
  SELECT id INTO v_ent FROM public.licensees WHERE id = public.entity_for_license(l.id) LIMIT 1;
  v_effective := COALESCE(NULLIF(_payload->>'effective_date','')::date, current_date);

  adverse := _action_key IN ('REFUSE_RENEWAL','BEGIN_SUSPENSION','SUSPEND','BEGIN_REVOCATION','REVOKE',
                             'ACCEPT_SURRENDER','MARK_EXPIRED','REFUSE_SURRENDER','REFUSE_REINSTATEMENT');

  IF _action_key IN ('IMPOSE_CONDITION','VARY_CONDITION','SATISFY_CONDITION') THEN
    PERFORM public.enforce_permission('license_management','manage_conditions');
  ELSIF _action_key IN ('APPROVE_RENEWAL','REFUSE_RENEWAL') THEN
    PERFORM public.enforce_permission('license_management','approve');
  ELSIF _action_key IN ('ISSUE_NOTICE','RECORD_REPRESENTATION','CLOSE_REPRESENTATION_WINDOW',
                        'WAIVE_REPRESENTATION_PERIOD','COMPLETE_EVIDENCE_REVIEW','COMPLETE_SURRENDER_REVIEW',
                        'COMPLETE_REINSTATEMENT_VERIFICATION','CLOSE_MATTER_NO_ACTION','BEGIN_REINSTATEMENT',
                        'BEGIN_EXPIRY_REVIEW','REINSTATE') OR adverse THEN
    PERFORM public.enforce_permission('license_management','manage_license_actions');
  ELSE
    PERFORM public.enforce_permission('license_management','workflow_action');
  END IF;

  -- single authority: the action must be currently offered by the server
  IF _action_key NOT IN ('IMPOSE_CONDITION','VARY_CONDITION','SATISFY_CONDITION') THEN
    v_avail := public.license_lifecycle_available_actions(l.id);
    SELECT a INTO v_offer FROM jsonb_array_elements(v_avail) a
     WHERE a->>'key' = _action_key
       AND (_payload->>'matter_id' IS NULL OR a->>'matter_id' IS NULL OR a->>'matter_id' = _payload->>'matter_id')
     LIMIT 1;
    IF v_offer IS NULL THEN
      RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023',
        DETAIL = 'Action ' || _action_key || ' is not available for this licence in its current state.';
    END IF;
    IF COALESCE((v_offer->>'requires_reason')::boolean,false) AND COALESCE(length(btrim(_reason)),0) < 10 THEN
      RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE='22023';
    END IF;
    -- Due-process blockers on adverse decisions can never be overridden.
    IF jsonb_array_length(COALESCE(v_offer->'blockers','[]'::jsonb)) > 0
       AND (COALESCE((v_offer->>'adverse')::boolean,false)
            OR _action_key IN ('REINSTATE','COMPLETE_EVIDENCE_REVIEW','COMPLETE_SURRENDER_REVIEW',
                               'COMPLETE_REINSTATEMENT_VERIFICATION','CLOSE_REPRESENTATION_WINDOW')
            OR NOT COALESCE((_payload->>'override_blockers')::boolean,false)) THEN
      RAISE EXCEPTION 'BLOCKED' USING ERRCODE='22023', DETAIL = v_offer->>'blockers';
    END IF;
  END IF;

  IF adverse AND COALESCE(length(btrim(_reason)),0) < 10 THEN
    RAISE EXCEPTION 'REASON_REQUIRED' USING ERRCODE='22023';
  END IF;

  IF l.status IN ('revoked','surrendered') THEN
    RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023';
  END IF;

  -- resolve the adverse matter this action belongs to (server-side)
  IF v_offer ? 'matter_id' AND NULLIF(v_offer->>'matter_id','') IS NOT NULL THEN
    SELECT * INTO am FROM public.license_lifecycle_matters
     WHERE id = (v_offer->>'matter_id')::uuid FOR UPDATE;
  END IF;

  SELECT * INTO m FROM public.license_lifecycle_matters
   WHERE license_id = l.id AND status = 'open' ORDER BY opened_at LIMIT 1;

  IF _action_key = 'START_RENEWAL' THEN
    IF l.status NOT IN ('active','restricted','expired') THEN RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023'; END IF;
    IF EXISTS (SELECT 1 FROM public.license_renewals x WHERE x.license_id = l.id AND x.status NOT IN ('approved','refused','withdrawn')) THEN
      RAISE EXCEPTION 'RENEWAL_ALREADY_OPEN' USING ERRCODE='22023';
    END IF;
    INSERT INTO public.license_renewals(license_id, initiated_by, status, previous_valid_until, notes)
    VALUES (l.id, uid, 'in_progress', l.valid_until, _reason) RETURNING id INTO v_renewal_id;
    INSERT INTO public.license_lifecycle_matters(license_id, matter_kind, title, reason, renewal_id, opened_by, due_at, waiting_on, metadata)
    VALUES (l.id, 'renewal', 'Licence renewal', _reason, v_renewal_id, uid, l.valid_until, 'regulator',
            jsonb_build_object('config_id', cfg->>'config_id', 'policy_snapshot', cfg))
    RETURNING id INTO v_matter_id;

  ELSIF _action_key = 'REQUEST_RENEWAL_INFORMATION' THEN
    SELECT * INTO r FROM public.license_renewals WHERE license_id = l.id AND status NOT IN ('approved','refused','withdrawn') ORDER BY created_at DESC LIMIT 1;
    IF r IS NULL THEN RAISE EXCEPTION 'NO_OPEN_RENEWAL' USING ERRCODE='22023'; END IF;
    UPDATE public.license_renewals SET status='information_requested', notes=COALESCE(_reason, notes), updated_at=now() WHERE id=r.id;
    UPDATE public.license_lifecycle_matters SET waiting_on='entity', reason=COALESCE(_reason, reason) WHERE license_id=l.id AND status='open' AND matter_kind='renewal';
    v_renewal_id := r.id;

  ELSIF _action_key IN ('APPROVE_RENEWAL','REFUSE_RENEWAL') THEN
    SELECT * INTO r FROM public.license_renewals WHERE license_id = l.id AND status NOT IN ('approved','refused','withdrawn') ORDER BY created_at DESC LIMIT 1;
    IF r IS NULL THEN RAISE EXCEPTION 'NO_OPEN_RENEWAL' USING ERRCODE='22023'; END IF;
    v_renewal_id := r.id;
    SELECT * INTO v_prev_term FROM public.license_terms WHERE license_id = l.id AND is_current LIMIT 1;

    IF _action_key = 'APPROVE_RENEWAL' THEN
      v_new_until := COALESCE((_payload->>'new_valid_until')::timestamptz,
                              GREATEST(COALESCE(l.valid_until, now()), now())
                                + make_interval(days => COALESCE(NULLIF(cfg->>'period_days','')::int,
                                                                 NULLIF(pol->>'period_days','')::int, 365)));
      UPDATE public.license_renewals SET status='approved', reviewed_by=uid, reviewed_at=now(),
             new_valid_until=v_new_until, decision_reason=_reason, updated_at=now() WHERE id=r.id;

      SELECT COALESCE(max(term_number),0) + 1 INTO v_term_no FROM public.license_terms WHERE license_id = l.id;
      IF v_prev_term.id IS NOT NULL THEN
        UPDATE public.license_terms SET is_current = false WHERE id = v_prev_term.id;
      END IF;
      INSERT INTO public.license_terms(license_id, term_number, term_kind, effective_from, effective_until,
        source_decision, renewal_id, matter_id, decision_actor, decision_at, conditions_snapshot, is_current, metadata)
      VALUES (l.id, v_term_no, 'renewal',
              COALESCE(v_prev_term.effective_until, l.valid_until, now()), v_new_until,
              'APPROVE_RENEWAL', r.id,
              (SELECT id FROM public.license_lifecycle_matters WHERE license_id=l.id AND status='open' AND matter_kind='renewal' ORDER BY opened_at LIMIT 1),
              uid, now(),
              COALESCE((SELECT jsonb_agg(jsonb_build_object('id',c.id,'category',c.category,'description',c.description,'status',c.status,'due_date',c.due_date))
                          FROM public.license_conditions c
                         WHERE c.license_id = l.id AND c.status NOT IN ('closed')), '[]'::jsonb),
              true,
              jsonb_build_object('policy_snapshot', cfg, 'decision_reason', _reason))
      RETURNING id INTO v_term_id;
      IF v_prev_term.id IS NOT NULL THEN
        UPDATE public.license_terms SET superseded_by = v_term_id, superseded_at = now() WHERE id = v_prev_term.id;
      END IF;

      UPDATE public.licenses SET valid_until=v_new_until,
             status = CASE WHEN status='expired' THEN 'active' ELSE status END, updated_at=now() WHERE id=l.id;
      new_status := (SELECT status FROM public.licenses WHERE id=l.id);
    ELSE
      UPDATE public.license_renewals SET status='refused', reviewed_by=uid, reviewed_at=now(), decision_reason=_reason, updated_at=now() WHERE id=r.id;
      UPDATE public.license_lifecycle_matters
         SET metadata = COALESCE(metadata,'{}'::jsonb) || jsonb_build_object(
               'refusal', jsonb_build_object('decided_by', uid, 'decided_at', now(),
                                             'rationale', _reason,
                                             'preserved_term_id', v_prev_term.id,
                                             'preserved_valid_until', l.valid_until))
       WHERE license_id = l.id AND status = 'open' AND matter_kind = 'renewal';
    END IF;
    UPDATE public.license_lifecycle_matters SET status='closed', closed_at=now(), closed_by=uid,
           stage='DECIDED', decision = _action_key WHERE license_id=l.id AND status='open' AND matter_kind='renewal';

  -- ================= A.9–A.13 matter entry points ====================
  ELSIF _action_key IN ('BEGIN_SUSPENSION','BEGIN_REVOCATION','BEGIN_SURRENDER','BEGIN_REINSTATEMENT',
                        'BEGIN_EXPIRY_REVIEW','APPLY_VARIATION') THEN
    v_kind := CASE _action_key WHEN 'BEGIN_SUSPENSION' THEN 'suspension'
                               WHEN 'BEGIN_REVOCATION' THEN 'revocation'
                               WHEN 'BEGIN_SURRENDER' THEN 'surrender'
                               WHEN 'BEGIN_REINSTATEMENT' THEN 'reinstatement'
                               WHEN 'BEGIN_EXPIRY_REVIEW' THEN 'expiry'
                               ELSE 'variation' END;
    cfg := public.license_lifecycle_config_resolve(l.id, v_kind);
    INSERT INTO public.license_lifecycle_matters(license_id, matter_kind, title, reason, opened_by, due_at,
      waiting_on, metadata, stage, source_kind, source_id, source_reference, legal_basis, owner_user_id, team,
      sla_due_at, related_matter_id, config_id, effective_date)
    VALUES (l.id, v_kind,
            COALESCE(NULLIF(_payload->>'title',''), initcap(replace(v_kind,'_',' ')) || ' review'),
            _reason, uid, (_payload->>'due_at')::timestamptz,
            CASE WHEN _action_key IN ('APPLY_VARIATION','BEGIN_SURRENDER') THEN 'entity' ELSE 'regulator' END,
            jsonb_build_object('policy_snapshot', cfg, 'payload', COALESCE(_payload,'{}'::jsonb)),
            CASE v_kind WHEN 'reinstatement' THEN 'VERIFICATION'
                        WHEN 'surrender' THEN 'SURRENDER_REVIEW'
                        WHEN 'expiry' THEN 'EXPIRY_REVIEW'
                        ELSE 'OPEN' END,
            NULLIF(_payload->>'source_kind',''), NULLIF(_payload->>'source_id','')::uuid,
            NULLIF(_payload->>'source_reference',''), NULLIF(_payload->>'legal_basis',''),
            COALESCE(NULLIF(_payload->>'owner_user_id','')::uuid, uid), NULLIF(_payload->>'team',''),
            (_payload->>'due_at')::timestamptz, NULLIF(_payload->>'related_matter_id','')::uuid,
            NULLIF(cfg->>'config_id','')::uuid, NULLIF(_payload->>'effective_date','')::date)
    RETURNING id INTO v_matter_id;

  -- ================= due process steps ===============================
  ELSIF _action_key = 'ISSUE_NOTICE' THEN
    cfg := public.license_lifecycle_config_resolve(l.id, am.matter_kind);
    v_deadline := COALESCE(NULLIF(_payload->>'representation_deadline','')::timestamptz,
                           now() + make_interval(days => COALESCE((cfg->>'representation_period_days')::int, 14)));
    INSERT INTO public.license_matter_notices(matter_id, license_id, notice_kind, notice_reference, subject, body,
      legal_basis, issued_by, representation_deadline, correspondence_thread_id, delivery_channel,
      delivery_evidence, delivery_confirmed_at, metadata)
    VALUES (am.id, l.id, 'proposed_action', NULLIF(_payload->>'notice_reference',''),
            COALESCE(NULLIF(_payload->>'subject',''), 'Notice of proposed ' || am.matter_kind),
            COALESCE(NULLIF(_payload->>'body',''), _reason),
            COALESCE(NULLIF(_payload->>'legal_basis',''), am.legal_basis), uid, v_deadline,
            NULLIF(_payload->>'correspondence_thread_id','')::uuid,
            COALESCE(NULLIF(_payload->>'delivery_channel',''),'email'),
            COALESCE(_payload->'delivery_evidence','[]'::jsonb),
            NULLIF(_payload->>'delivery_confirmed_at','')::timestamptz,
            jsonb_build_object('payload', COALESCE(_payload,'{}'::jsonb)));
    UPDATE public.license_lifecycle_matters
       SET stage = CASE WHEN COALESCE((cfg->>'representation_period_days')::int,14) > 0
                        THEN 'REPRESENTATION_WINDOW' ELSE 'EVIDENCE_REVIEW' END,
           waiting_on = 'entity',
           legal_basis = COALESCE(NULLIF(_payload->>'legal_basis',''), legal_basis),
           sla_due_at = v_deadline, due_at = COALESCE(due_at, v_deadline)
     WHERE id = am.id;
    v_matter_id := am.id;

  ELSIF _action_key = 'RECORD_REPRESENTATION' THEN
    SELECT * INTO v_notice FROM public.license_matter_notices
     WHERE matter_id = am.id AND notice_kind='proposed_action' ORDER BY issued_at DESC LIMIT 1;
    INSERT INTO public.license_matter_representations(matter_id, license_id, notice_id, received_at, received_via,
      submitter_name, submitted_by, summary, documents, is_late, recorded_by, metadata)
    VALUES (am.id, l.id, v_notice.id,
            COALESCE(NULLIF(_payload->>'received_at','')::timestamptz, now()),
            COALESCE(NULLIF(_payload->>'received_via',''),'email'),
            NULLIF(_payload->>'submitter_name',''), NULLIF(_payload->>'submitted_by','')::uuid,
            COALESCE(NULLIF(_payload->>'summary',''), _reason),
            COALESCE(_payload->'documents','[]'::jsonb),
            (v_notice.representation_deadline IS NOT NULL
             AND COALESCE(NULLIF(_payload->>'received_at','')::timestamptz, now()) > v_notice.representation_deadline),
            uid, jsonb_build_object('payload', COALESCE(_payload,'{}'::jsonb)));
    UPDATE public.license_lifecycle_matters SET waiting_on='regulator' WHERE id = am.id;
    v_matter_id := am.id;

  ELSIF _action_key IN ('CLOSE_REPRESENTATION_WINDOW','WAIVE_REPRESENTATION_PERIOD') THEN
    IF _action_key = 'WAIVE_REPRESENTATION_PERIOD' THEN
      SELECT * INTO v_notice FROM public.license_matter_notices
       WHERE matter_id = am.id AND notice_kind='proposed_action' ORDER BY issued_at DESC LIMIT 1;
      INSERT INTO public.license_matter_representations(matter_id, license_id, notice_id, received_via,
        summary, is_waiver, waiver_reason, recorded_by)
      VALUES (am.id, l.id, v_notice.id, 'waiver', 'Representation period waived', true, _reason, uid);
    END IF;
    UPDATE public.license_lifecycle_matters SET stage='EVIDENCE_REVIEW', waiting_on='regulator' WHERE id = am.id;
    v_matter_id := am.id;

  ELSIF _action_key IN ('COMPLETE_EVIDENCE_REVIEW','COMPLETE_SURRENDER_REVIEW','COMPLETE_REINSTATEMENT_VERIFICATION') THEN
    UPDATE public.license_lifecycle_matters
       SET stage='DECISION_READY', waiting_on='regulator',
           legal_basis = COALESCE(NULLIF(_payload->>'legal_basis',''), legal_basis),
           metadata = COALESCE(metadata,'{}'::jsonb) || jsonb_build_object(
             lower(_action_key), jsonb_build_object('by', uid, 'at', now(), 'note', _reason))
     WHERE id = am.id;
    v_matter_id := am.id;

  ELSIF _action_key = 'CLOSE_MATTER_NO_ACTION' THEN
    v_close_matter := am.id; v_matter_id := am.id;
    v_kind := am.matter_kind;

  -- ================= decisions =======================================
  ELSIF _action_key = 'SUSPEND' THEN
    IF l.status NOT IN ('active','restricted') THEN RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023'; END IF;
    new_status := 'suspended'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'suspension';
    -- DEF-E3-71 (owner decision 2026-12-21): a suspension dated after today is decided now and
    -- takes effect on its date; the licence keeps its status until then.
    IF v_effective > current_date THEN v_pending_status := 'suspended'; new_status := NULL; END IF;
  ELSIF _action_key = 'REVOKE' THEN
    new_status := 'revoked'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'revocation';
  ELSIF _action_key = 'REINSTATE' THEN
    IF l.status NOT IN ('suspended','restricted') THEN RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023'; END IF;
    new_status := 'active'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'reinstatement';
  ELSIF _action_key = 'REFUSE_REINSTATEMENT' THEN
    v_close_matter := am.id; v_matter_id := am.id; v_kind := 'reinstatement';
  ELSIF _action_key = 'ACCEPT_SURRENDER' THEN
    new_status := 'surrendered'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'surrender';
  ELSIF _action_key = 'REFUSE_SURRENDER' THEN
    v_close_matter := am.id; v_matter_id := am.id; v_kind := 'surrender';
  ELSIF _action_key = 'MARK_EXPIRED' THEN
    IF l.valid_until IS NULL OR l.valid_until > now() THEN RAISE EXCEPTION 'INVALID_FROM_STATE' USING ERRCODE='22023'; END IF;
    new_status := 'expired'; v_close_matter := am.id; v_matter_id := am.id; v_kind := 'expiry';

  ELSIF _action_key = 'APPROVE_VARIATION' THEN
    UPDATE public.license_lifecycle_matters SET status='closed', closed_at=now(), closed_by=uid,
           stage='DECIDED', decision='APPROVED'
     WHERE license_id=l.id AND status='open' AND matter_kind='variation';
  ELSE
    RAISE EXCEPTION 'UNKNOWN_ACTION' USING ERRCODE='22023';
  END IF;

  -- ---------------- decision record + matter closure -----------------
  IF v_close_matter IS NOT NULL THEN
    cfg := public.license_lifecycle_config_resolve(l.id, v_kind);
    SELECT COALESCE(NULLIF(am.legal_basis,''),
                    (SELECT n.legal_basis FROM public.license_matter_notices n
                      WHERE n.matter_id = am.id ORDER BY n.issued_at DESC LIMIT 1))
      INTO v_legal;

    INSERT INTO public.license_decisions(matter_id, license_id, entity_id, decision_type, decision, authority,
      actor_id, maker_id, checker_id, effective_date, rationale, legal_basis, conditions, remediation,
      artifact_reference, appealable, appeal_deadline, from_status, to_status, metadata)
    VALUES (am.id, l.id, v_ent, v_kind,
            CASE _action_key WHEN 'CLOSE_MATTER_NO_ACTION' THEN 'no_action' ELSE lower(_action_key) END,
            NULLIF(cfg->>'decision_authority',''), uid, am.opened_by, uid,
            v_effective, _reason, v_legal,
            COALESCE(_payload->'conditions','[]'::jsonb), COALESCE(_payload->'remediation','[]'::jsonb),
            NULLIF(_payload->>'artifact_reference',''),
            (_action_key IN ('SUSPEND','REVOKE','ACCEPT_SURRENDER','MARK_EXPIRED','REFUSE_SURRENDER','REFUSE_REINSTATEMENT')
              AND COALESCE((cfg->>'appealable')::boolean,true)),
            CASE WHEN _action_key IN ('SUSPEND','REVOKE','ACCEPT_SURRENDER','MARK_EXPIRED','REFUSE_SURRENDER','REFUSE_REINSTATEMENT')
                      AND COALESCE((cfg->>'appealable')::boolean,true)
                 THEN now() + make_interval(days => COALESCE((cfg->>'appeal_window_days')::int,30)) END,
            old_status, COALESCE(new_status, v_pending_status, old_status),
            jsonb_build_object('payload', COALESCE(_payload,'{}'::jsonb), 'config_id', cfg->>'config_id'))
    RETURNING id INTO v_decision_id;

    UPDATE public.license_lifecycle_matters
       SET status='closed', closed_at=now(), closed_by=uid, stage='DECIDED',
           decision=_action_key, decision_id=v_decision_id,
           effective_date = COALESCE(effective_date, v_effective),
           legal_basis = COALESCE(legal_basis, v_legal)
     WHERE id = v_close_matter;
  END IF;

  IF new_status IS NOT NULL AND new_status <> old_status THEN
    UPDATE public.licenses SET status = new_status, pending_status = NULL, pending_status_effective_date = NULL,
           pending_decision_id = NULL, updated_at = now() WHERE id = l.id;
  END IF;

  IF v_pending_status IS NOT NULL THEN
    UPDATE public.licenses SET pending_status = v_pending_status, pending_status_effective_date = v_effective,
           pending_decision_id = v_decision_id, updated_at = now() WHERE id = l.id;
  END IF;

  INSERT INTO public.license_actions(license_id, action_type, actor_id, reason, old_status, new_status, metadata)
  VALUES (l.id, lower(_action_key), uid, _reason, old_status, COALESCE(new_status, old_status),
          jsonb_build_object('payload', COALESCE(_payload,'{}'::jsonb), 'pending_status', v_pending_status, 'matter_id', v_matter_id,
                             'renewal_id', v_renewal_id, 'term_id', v_term_id, 'decision_id', v_decision_id));

  INSERT INTO public.audit_logs(user_id, action, entity_type, entity_id, metadata)
  VALUES (uid, 'license.lifecycle.' || lower(_action_key), 'license', l.id,
          jsonb_build_object('from', old_status, 'to', COALESCE(new_status, old_status), 'reason', _reason,
                             'term_id', v_term_id, 'matter_id', v_matter_id, 'decision_id', v_decision_id,
                             'payload', COALESCE(_payload,'{}'::jsonb)));

  RETURN public.license_case(l.id, 'internal');
END $function$;

CREATE OR REPLACE FUNCTION public.entity360_overview(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  res jsonb;
  ent record;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_in_scope(u,_entity_id, 'overview') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  SELECT l.id, l.name, l.status, l.public_slug, l.systemic_importance,
         s.name AS sector_name, ss.name AS sub_sector_name, c.name AS category_name,
         st.label AS identity_status, ls.label AS lifecycle_stage, l.party_id,
         l.merged_into_entity_id, l.structure_version
    INTO ent
  FROM public.licensees l
  LEFT JOIN public.sectors s ON s.id = l.sector_id
  LEFT JOIN public.sub_sectors ss ON ss.id = l.sub_sector_id
  LEFT JOIN public.categories c ON c.id = l.category_id
  LEFT JOIN public.entity_identity_statuses st ON st.id = l.identity_status_id
  LEFT JOIN public.lifecycle_stages ls ON ls.id = l.lifecycle_stage_id
  WHERE l.id = _entity_id;

  IF ent.id IS NULL THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  res := jsonb_build_object(
    'found', true,
    'entity', jsonb_build_object(
      'id', ent.id, 'name', ent.name, 'status', ent.status,
      'public_slug', ent.public_slug, 'systemic_importance', ent.systemic_importance,
      'sector', ent.sector_name, 'sub_sector', ent.sub_sector_name, 'category', ent.category_name,
      'identity_status', ent.identity_status, 'lifecycle_stage', ent.lifecycle_stage,
      'party_id', ent.party_id, 'merged_into_entity_id', ent.merged_into_entity_id,
      'structure_version', ent.structure_version),
    'sections', (
      SELECT jsonb_object_agg(sec, public.e360_section_in_scope(u,_entity_id, sec))
      FROM unnest(ARRAY['identity','licences','ownership','relationships','governance','fit_and_proper',
        'fit_and_proper_evidence','business_profile','prudential','returns','risk','supervision',
        'market_conduct','aml','aml_confidential','resilience','examinations','enforcement',
        'regulatory_requests','documents','correspondence','timeline','provenance']) sec
    )
  );

  IF public.e360_section_in_scope(u,_entity_id,'licences') THEN
    res := res || jsonb_build_object('licences', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('id', li.id, 'license_number', li.license_number,
        'license_type', li.license_type, 'status', li.status, 'issued_at', li.issued_at,
        'valid_until', li.valid_until, 'is_primary', el.is_primary,
        'effective_from', el.effective_from, 'effective_to', el.effective_to)
        ORDER BY el.is_primary DESC NULLS LAST, li.issued_at DESC NULLS LAST)
      FROM public.entity_licenses el JOIN public.licenses li ON li.id = el.license_id
      WHERE el.entity_id = _entity_id), '[]'::jsonb));
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'ownership') THEN
    res := res || jsonb_build_object('ownership_summary', (
      SELECT jsonb_build_object('current_holders', count(*),
        'controllers', count(*) FILTER (WHERE oi.is_controller),
        'ubos', count(*) FILTER (WHERE oi.is_ubo))
      FROM public.ownership_interests oi
      WHERE oi.owned_entity_id = _entity_id AND oi.effective_to IS NULL AND oi.superseded_at IS NULL));
    res := res || jsonb_build_object('governance_summary', (
      SELECT jsonb_build_object('current_appointments', count(*),
        'awaiting_approval', count(*) FILTER (WHERE a.regulatory_approval_status IS DISTINCT FROM 'approved'))
      FROM public.entity_appointments a
      WHERE a.entity_id = _entity_id AND a.effective_to IS NULL AND a.superseded_at IS NULL));
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'fit_and_proper') THEN
    res := res || jsonb_build_object('fp_summary', (
      SELECT jsonb_build_object('total', count(*),
        'open', count(*) FILTER (WHERE f.closed_at IS NULL),
        'determined', count(*) FILTER (WHERE f.determined_at IS NOT NULL))
      FROM public.fp_assessments f WHERE f.licensee_id = _entity_id));
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'returns') THEN
    res := res || jsonb_build_object('returns_summary', (
      SELECT jsonb_build_object(
        'obligations', (SELECT count(*) FROM public.entity_reporting_obligations o
                         WHERE o.entity_id = _entity_id AND lower(o.status) = 'active'),
        'filings', count(*),
        'accepted', count(*) FILTER (WHERE lower(rf.status) = 'accepted'),
        'awaiting_review', count(*) FILTER (WHERE lower(rf.status) IN ('submitted','under_review')),
        'overdue', count(*) FILTER (WHERE lower(rf.status) <> 'accepted' AND p.due_date < current_date))
      FROM public.return_filings rf
      LEFT JOIN public.reporting_periods p ON p.id = rf.reporting_period_id
      WHERE rf.entity_id = _entity_id));
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'risk') THEN
    res := res
      || jsonb_build_object('risk', (
        SELECT jsonb_build_object('overall_rating', r.overall_rating, 'risk_score', r.risk_score,
          'assessment_date', r.assessment_date, 'risk_factors', r.risk_factors)
        FROM public.risk_ratings r WHERE r.entity_id = _entity_id
        ORDER BY r.assessment_date DESC NULLS LAST, r.created_at DESC LIMIT 1))
      || jsonb_build_object('risk_score_current', (
        SELECT jsonb_build_object('score', rs.score, 'band', rs.band, 'period_key', rs.period_key,
          'computed_at', rs.computed_at)
        FROM public.entity_risk_scores rs
        WHERE rs.entity_id = _entity_id AND rs.is_current LIMIT 1));
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'supervision') THEN
    res := res || jsonb_build_object('supervision', jsonb_build_object(
      'assignment', (SELECT jsonb_build_object('supervisor_name', a.supervisor_name, 'team', a.team,
          'supervisory_cycle', a.supervisory_cycle, 'cycle_start', a.cycle_start, 'cycle_end', a.cycle_end)
        FROM public.entity_supervision_assignments a
        WHERE a.entity_id = _entity_id AND a.status = 'active' AND a.effective_to IS NULL
        ORDER BY a.effective_from DESC LIMIT 1),
      'plans', (SELECT count(*) FROM public.supervisory_plans sp WHERE sp.entity_id = _entity_id),
      'open_actions', (SELECT count(*) FROM public.supervisory_plan_actions sa
        JOIN public.supervisory_plans sp ON sp.id = sa.plan_id
        WHERE sp.entity_id = _entity_id AND sa.status <> 'completed')));
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'prudential') THEN
    res := res || jsonb_build_object('prudential', jsonb_build_object(
      'assessments', (SELECT count(*) FROM public.prudential_assessments pa WHERE pa.entity_id = _entity_id),
      -- Fix 8: only the current risk-of-record entry, and only for staff who may read it.
      'latest_rating', (SELECT r.overall_rating FROM public.prudential_risk_of_record r
        WHERE r.entity_id = _entity_id AND r.is_current
          AND public.prudential_risk_of_record_can_read(u, _entity_id)),
      'metrics_reported', (SELECT count(DISTINCT mv.regulatory_metric_id)
        FROM public.return_metric_values mv WHERE mv.entity_id = _entity_id)));
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'market_conduct') THEN
    res := res || jsonb_build_object('market_conduct', jsonb_build_object(
      'complaints', (SELECT count(*) FROM public.complaints c WHERE c.licensee_id = _entity_id),
      'open_complaints', (SELECT count(*) FROM public.complaints c
        WHERE c.licensee_id = _entity_id AND c.closed_at IS NULL),
      'alerts_open', (SELECT count(*) FROM public.conduct_alerts ca
        WHERE ca.licensee_id = _entity_id AND ca.closed_at IS NULL)));
  END IF;

  -- EPIC 4 / AML hardening: the legacy AML block is retired here exactly as it
  -- already is in entity360_section(). It read `aml_assessments` and
  -- `aml_findings` -- historical stores, the second of which no longer exists,
  -- so the overview raised `relation does not exist` for every user allowed the
  -- AML section. AML truth for an entity is served solely by aml_entity_panel()
  -- over the canonical supervisory spine.

  IF public.e360_section_in_scope(u,_entity_id,'resilience') THEN
    res := res || jsonb_build_object('resilience', jsonb_build_object(
      'arrangements', (SELECT count(*) FROM public.resilience_arrangements ra
        WHERE ra.entity_id = _entity_id AND ra.status = 'active'),
      'critical_providers', (SELECT count(*) FROM public.resilience_arrangements ra
        WHERE ra.entity_id = _entity_id AND ra.criticality = 'critical' AND ra.status = 'active'),
      'open_incidents', (SELECT count(*) FROM public.resilience_incidents ri
        WHERE ri.entity_id = _entity_id AND ri.status <> 'closed')));
  END IF;

  -- Examination figures follow the examination and finding read rules: only examinations the caller
  -- may read for this institution, and only findings the caller may open (DEF-E3-188).
  IF public.e360_section_in_scope(u,_entity_id,'examinations') AND public.can_read_examination(u, _entity_id) THEN
    res := res || jsonb_build_object('examinations', jsonb_build_object(
      'total', (SELECT count(*) FROM public.examinations e WHERE e.entity_id = _entity_id
        AND public.can_read_examination_in_domain(u, e.entity_id, e.domain_code)),
      'in_progress', (SELECT count(*) FROM public.examinations e
        WHERE e.entity_id = _entity_id AND e.closed_at IS NULL
        AND public.can_read_examination_in_domain(u, e.entity_id, e.domain_code)),
      'open_findings', (SELECT count(*) FROM public.supervisory_finding sf
        JOIN public.examinations e ON e.id = sf.examination_id
        WHERE e.entity_id = _entity_id
          AND public.can_read_examination_in_domain(u, e.entity_id, e.domain_code)
          AND public.supervisory_finding_can_read(sf) AND public.supervisory_finding_entity_scope_allows(u, sf.entity_id, sf.domain_code)
          AND lower(coalesce(sf.status,'')) NOT IN ('closed','withdrawn','superseded'))));
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'enforcement') THEN
    res := res || jsonb_build_object('enforcement', jsonb_build_object(
      'total', (SELECT count(*) FROM public.enforcement_actions ea WHERE ea.entity_id = _entity_id),
      'open', (SELECT count(*) FROM public.enforcement_actions ea
        WHERE ea.entity_id = _entity_id AND ea.closed_at IS NULL)));
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'regulatory_requests') THEN
    res := res || jsonb_build_object('regulatory_requests', jsonb_build_object(
      'total', (SELECT count(*) FROM public.regulatory_requests rr WHERE rr.entity_id = _entity_id),
      'open', (SELECT count(*) FROM public.regulatory_requests rr
        WHERE rr.entity_id = _entity_id AND rr.closed_at IS NULL),
      'change_sets_pending', (SELECT count(*) FROM public.entity_change_sets cs
        WHERE cs.entity_id = _entity_id AND cs.status NOT IN ('applied','rejected'))));
  END IF;

  RETURN res;
END;
$function$;

CREATE OR REPLACE FUNCTION public.entity360_timeline(_entity_id uuid, _domains text[] DEFAULT NULL::text[], _from timestamp with time zone DEFAULT NULL::timestamp with time zone, _to timestamp with time zone DEFAULT NULL::timestamp with time zone, _limit integer DEFAULT 100, _offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  lim int := LEAST(GREATEST(COALESCE(_limit,100),1), 500);
  off int := GREATEST(COALESCE(_offset,0),0);
  total int;
  events jsonb;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_in_scope(u,_entity_id, 'timeline') THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  CREATE TEMP TABLE IF NOT EXISTS _e360_tl (
    occurred_at timestamptz, domain text, event_type text,
    title text, detail text, source_table text, source_id uuid
  ) ON COMMIT DROP;
  DELETE FROM _e360_tl WHERE true;

  IF public.e360_section_in_scope(u,_entity_id,'licences') THEN
    INSERT INTO _e360_tl
    SELECT el.effective_from, 'licensing', 'licence_linked',
      COALESCE(li.license_number, 'Licence'), li.license_type, 'entity_licenses', el.id
    FROM public.entity_licenses el LEFT JOIN public.licenses li ON li.id = el.license_id
    WHERE el.entity_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'ownership') THEN
    INSERT INTO _e360_tl
    SELECT oi.effective_from, 'ownership', 'ownership_recorded',
      COALESCE(p.display_name,'Owner'),
      concat_ws(' ', oi.economic_interest_percentage::text, '% economic interest'),
      'ownership_interests', oi.id
    FROM public.ownership_interests oi LEFT JOIN public.parties p ON p.id = oi.owner_party_id
    WHERE oi.owned_entity_id = _entity_id;

    INSERT INTO _e360_tl
    SELECT a.effective_from, 'governance', 'appointment_recorded',
      COALESCE(p.display_name,'Officer'), rt.label, 'entity_appointments', a.id
    FROM public.entity_appointments a
    LEFT JOIN public.parties p ON p.id = a.person_party_id
    LEFT JOIN public.role_types rt ON rt.id = a.role_type_id
    WHERE a.entity_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'returns') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(rf.submitted_at, rf.created_at), 'returns', 'filing_' || rf.status,
      rf.filing_reference, pr.period_label, 'return_filings', rf.id
    FROM public.return_filings rf
    LEFT JOIN public.reporting_periods pr ON pr.id = rf.reporting_period_id
    WHERE rf.entity_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'risk') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(r.assessment_date::timestamptz, r.created_at), 'risk', 'risk_rating_set',
      r.overall_rating, r.notes, 'risk_ratings', r.id
    FROM public.risk_ratings r WHERE r.entity_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'examinations') THEN
    INSERT INTO _e360_tl
    SELECT e.created_at, 'examination', 'examination_' || COALESCE(e.stage,'opened'),
      e.reference, e.title, 'examinations', e.id
    FROM public.examinations e WHERE e.entity_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'enforcement') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(ea.date_opened::timestamptz, ea.created_at), 'enforcement', 'enforcement_' || ea.status,
      ea.case_number, ea.enforcement_type, 'enforcement_actions', ea.id
    FROM public.enforcement_actions ea WHERE ea.entity_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'market_conduct') THEN
    INSERT INTO _e360_tl
    SELECT c.created_at, 'conduct', 'complaint_' || c.status, c.complaint_number, c.subject,
      'complaints', c.id
    FROM public.complaints c WHERE c.licensee_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'aml') THEN
    INSERT INTO _e360_tl
    SELECT a.assessment_date::timestamptz, 'aml', 'aml_assessment_' || a.status,
      a.reference, a.residual_rating, 'aml_assessments', a.id
    FROM public.aml_assessments a WHERE a.entity_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'resilience') THEN
    INSERT INTO _e360_tl
    SELECT ri.occurred_at, 'resilience', 'incident_' || ri.status, ri.reference, ri.summary,
      'resilience_incidents', ri.id
    FROM public.resilience_incidents ri WHERE ri.entity_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'regulatory_requests') THEN
    INSERT INTO _e360_tl
    SELECT rr.created_at, 'requests', 'request_' || rr.status, rr.request_number, rr.summary,
      'regulatory_requests', rr.id
    FROM public.regulatory_requests rr WHERE rr.entity_id = _entity_id;

    INSERT INTO _e360_tl
    SELECT cs.created_at, 'change', 'change_set_' || cs.status, cs.change_set_number, cs.summary,
      'entity_change_sets', cs.id
    FROM public.entity_change_sets cs WHERE cs.entity_id = _entity_id;
  END IF;

  IF public.e360_section_in_scope(u,_entity_id,'correspondence') THEN
    INSERT INTO _e360_tl
    SELECT COALESCE(t.received_at, t.created_at), 'correspondence', 'thread_' || t.status,
      t.reference, t.subject, 'correspondence_threads', t.id
    FROM public.correspondence_threads t WHERE t.licensee_id = _entity_id;
  END IF;

  SELECT count(*) INTO total FROM _e360_tl
  WHERE occurred_at IS NOT NULL
    AND (_domains IS NULL OR domain = ANY(_domains))
    AND (_from IS NULL OR occurred_at >= _from)
    AND (_to IS NULL OR occurred_at <= _to);

  SELECT COALESCE(jsonb_agg(to_jsonb(t) ORDER BY t.occurred_at DESC), '[]'::jsonb) INTO events
  FROM (
    SELECT * FROM _e360_tl
    WHERE occurred_at IS NOT NULL
      AND (_domains IS NULL OR domain = ANY(_domains))
      AND (_from IS NULL OR occurred_at >= _from)
      AND (_to IS NULL OR occurred_at <= _to)
    ORDER BY occurred_at DESC
    LIMIT lim OFFSET off
  ) t;

  RETURN jsonb_build_object('total', total, 'limit', lim, 'offset', off, 'events', events);
END;
$function$;

CREATE OR REPLACE FUNCTION public.entity360_section(_entity_id uuid, _section text, _as_of timestamp with time zone DEFAULT NULL::timestamp with time zone, _limit integer DEFAULT 100, _offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  u uuid := auth.uid();
  lim int := LEAST(GREATEST(COALESCE(_limit,100),1), 500);
  off int := GREATEST(COALESCE(_offset,0),0);
  asof timestamptz := COALESCE(_as_of, now());
  rows jsonb := '[]'::jsonb;
BEGIN
  IF u IS NULL OR NOT public.is_internal_staff(u) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;
  IF NOT public.e360_section_in_scope(u,_entity_id,_section) THEN
    RETURN jsonb_build_object('section', _section, 'allowed', false, 'rows', '[]'::jsonb);
  END IF;

  IF _section = 'identity' THEN
    rows := COALESCE((SELECT jsonb_agg(x ORDER BY x->>'is_primary' DESC) FROM (
      SELECT jsonb_build_object('id', i.id, 'type', it.label, 'value', i.identifier_value,
        'normalized_value', i.normalized_value, 'scope', i.uniqueness_scope,
        'verification_status', i.verification_status, 'is_primary', i.is_primary,
        'effective_from', i.effective_from, 'effective_to', i.effective_to) AS x
      FROM public.entity_identifiers i
      LEFT JOIN public.entity_identifier_types it ON it.id = i.identifier_type_id
      WHERE i.entity_id = _entity_id
        AND (_as_of IS NULL OR (i.effective_from <= asof AND (i.effective_to IS NULL OR i.effective_to > asof)))
      LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'business_profile' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', f.id, 'concept', dc.name, 'concept_key', dc.code,
        'value', COALESCE(f.value_text, f.value_number::text, f.value_date::text,
                          f.value_datetime::text, f.value_boolean::text, f.value_json::text),
        'valid_from', f.valid_from, 'valid_to', f.valid_to,
        'approval_status', f.approval_status, 'verified_at', f.verified_at) AS x
      FROM public.entity_facts f
      LEFT JOIN public.data_concepts dc ON dc.id = f.data_concept_id
      WHERE f.entity_id = _entity_id AND f.superseded_at IS NULL
        AND (_as_of IS NULL OR (f.valid_from <= asof AND (f.valid_to IS NULL OR f.valid_to > asof)))
      ORDER BY dc.name LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'licences' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', li.id, 'license_number', li.license_number,
        'license_type', li.license_type, 'status', li.status, 'issued_at', li.issued_at,
        'valid_from', li.valid_from, 'valid_until', li.valid_until,
        'is_primary', el.is_primary, 'effective_from', el.effective_from,
        'effective_to', el.effective_to, 'source', el.source) AS x
      FROM public.entity_licenses el JOIN public.licenses li ON li.id = el.license_id
      WHERE el.entity_id = _entity_id
        AND (_as_of IS NULL OR (el.effective_from <= asof AND (el.effective_to IS NULL OR el.effective_to > asof)))
      ORDER BY el.is_primary DESC NULLS LAST, li.issued_at DESC NULLS LAST
      LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'ownership' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', oi.id, 'owner_party_id', oi.owner_party_id,
        'owner_name', p.display_name, 'owner_kind', p.party_kind,
        'economic_interest_percentage', oi.economic_interest_percentage,
        'voting_rights_percentage', oi.voting_rights_percentage,
        'beneficial_interest_percentage', oi.beneficial_interest_percentage,
        'is_direct', oi.is_direct, 'is_controller', oi.is_controller,
        'recorded_ubo', oi.is_ubo,
        'ownership_type', ot.label,
        'owner_entity_id', lo.id,
        'source', CASE WHEN oi.source_change_set_id IS NOT NULL THEN 'Governed change set'
                       WHEN oi.source_submission_id IS NOT NULL THEN 'Regulatory submission'
                       ELSE 'Regulator record' END,
        'approval_status', oi.approval_status, 'valid_from', oi.effective_from,
        'valid_to', oi.effective_to) AS x
      FROM public.ownership_interests oi
      LEFT JOIN public.ownership_types ot ON ot.id = oi.ownership_type_id
      LEFT JOIN public.licensees lo ON lo.party_id = oi.owner_party_id
      LEFT JOIN public.parties p ON p.id = oi.owner_party_id
      WHERE oi.owned_entity_id = _entity_id
        AND (_as_of IS NULL
             OR (oi.effective_from <= asof
                 AND (oi.effective_to IS NULL OR oi.effective_to > asof)
                 AND (oi.superseded_at IS NULL OR oi.superseded_at > asof)))
      ORDER BY oi.economic_interest_percentage DESC NULLS LAST
      LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'relationships' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', r.id,
        'related_party_id', CASE WHEN r.source_party_id = e.ep THEN r.target_party_id ELSE r.source_party_id END,
        'related_entity_name', CASE WHEN r.source_party_id = e.ep THEN COALESCE(lt.name, pt.display_name)
                                    ELSE COALESCE(ls.name, ps.display_name) END,
        'related_party_kind', CASE WHEN r.source_party_id = e.ep THEN pt.party_kind ELSE ps.party_kind END,
        'related_entity_id', CASE WHEN r.source_party_id = e.ep THEN lt.id ELSE ls.id END,
        'relationship_type', CASE WHEN r.source_party_id = e.ep THEN rt.label ELSE COALESCE(irt.label, rt.label) END,
        'relationship_key', CASE WHEN r.source_party_id = e.ep THEN rt.key ELSE COALESCE(irt.key, rt.key) END,
        'perspective', CASE WHEN r.source_party_id = e.ep THEN 'DIRECT' ELSE 'INVERSE' END,
        'status', r.status, 'valid_from', r.effective_from, 'valid_to', r.effective_to,
        'source', CASE WHEN r.source_change_set_id IS NOT NULL THEN 'Governed change set'
                       WHEN r.source_submission_id IS NOT NULL THEN 'Regulatory submission'
                       ELSE 'Regulator record' END) AS x
      FROM public.party_relationships r
      CROSS JOIN (SELECT party_id AS ep FROM public.licensees WHERE id = _entity_id) e
      JOIN public.relationship_types rt ON rt.id = r.relationship_type_id
      LEFT JOIN public.relationship_types irt ON irt.id = rt.inverse_relationship_type_id
      LEFT JOIN public.parties ps ON ps.id = r.source_party_id
      LEFT JOIN public.parties pt ON pt.id = r.target_party_id
      LEFT JOIN public.licensees ls ON ls.party_id = r.source_party_id
      LEFT JOIN public.licensees lt ON lt.party_id = r.target_party_id
      WHERE r.superseded_at IS NULL
        AND (r.entity_id = _entity_id OR r.source_party_id = e.ep OR r.target_party_id = e.ep)
        AND (_as_of IS NULL
             OR (r.effective_from <= asof
                 AND (r.effective_to IS NULL OR r.effective_to > asof)
                 AND (r.superseded_at IS NULL OR r.superseded_at > asof)))
      ORDER BY r.effective_from DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'governance' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', a.id, 'person_party_id', a.person_party_id,
        'person_name', p.display_name, 'role', rt.label, 'role_key', rt.key,
        'is_executive', a.is_executive, 'status', a.status,
        'regulatory_approval_status', a.regulatory_approval_status,
        'appointment_date', a.appointment_date, 'effective_from', a.effective_from,
        'effective_to', a.effective_to, 'fp_individual_id', a.fp_individual_id) AS x
      FROM public.entity_appointments a
      LEFT JOIN public.parties p ON p.id = a.person_party_id
      LEFT JOIN public.role_types rt ON rt.id = a.role_type_id
      WHERE a.entity_id = _entity_id
        AND (_as_of IS NULL
             OR (a.effective_from <= asof
                 AND (a.effective_to IS NULL OR a.effective_to > asof)
                 AND (a.superseded_at IS NULL OR a.superseded_at > asof)))
      ORDER BY a.effective_from DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'fit_and_proper' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', f.id, 'individual_name', ind.full_name,
        'assessment_type', f.assessment_type, 'status', f.status, 'pq_state', f.pq_state,
        'submitted_at', f.submitted_at, 'determined_at', f.determined_at,
        'closed_at', f.closed_at) AS x
      FROM public.fp_assessments f
      LEFT JOIN public.fp_individuals ind ON ind.id = f.individual_id
      WHERE f.licensee_id = _entity_id
      ORDER BY f.submitted_at DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'returns' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', rf.id, 'filing_reference', rf.filing_reference,
        'status', rf.status, 'period_label', p.period_label, 'due_date', p.due_date,
        'submitted_at', rf.submitted_at, 'accepted_at', rf.accepted_at,
        'version', rf.current_version_number, 'return_definition_id', rf.return_definition_id) AS x
      FROM public.return_filings rf
      LEFT JOIN public.reporting_periods p ON p.id = rf.reporting_period_id
      WHERE rf.entity_id = _entity_id
      ORDER BY p.due_date DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'risk' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', r.id, 'overall_rating', r.overall_rating,
        'risk_score', r.risk_score, 'assessment_date', r.assessment_date,
        'risk_factors', r.risk_factors, 'mitigation_measures', r.mitigation_measures) AS x
      FROM public.risk_ratings r WHERE r.entity_id = _entity_id
      ORDER BY r.assessment_date DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'supervision' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', sp.id, 'status', sp.status,
        'approval_status', sp.approval_status, 'created_from', sp.created_from,
        'created_at', sp.created_at,
        'open_actions', (SELECT count(*) FROM public.supervisory_plan_actions sa
          WHERE sa.plan_id = sp.id AND sa.status <> 'completed')) AS x
      FROM public.supervisory_plans sp WHERE sp.entity_id = _entity_id
      ORDER BY sp.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'prudential' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', pa.id, 'period_start', pa.period_start,
        'period_end', pa.period_end, 'overall_rating', pa.overall_rating,
        'status', pa.status, 'conclusion', pa.conclusion, 'approved_at', pa.approved_at) AS x
      FROM public.prudential_assessments pa WHERE pa.entity_id = _entity_id
      ORDER BY pa.period_end DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'market_conduct' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', c.id, 'complaint_number', c.complaint_number,
        'subject', c.subject, 'status', c.status, 'severity', c.severity,
        'created_at', c.created_at, 'closed_at', c.closed_at, 'sla_due_at', c.sla_due_at) AS x
      FROM public.complaints c WHERE c.licensee_id = _entity_id
      ORDER BY c.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'aml' THEN
    -- EPIC 4 / W3: the legacy AML block is retired. AML truth is served solely by
    -- aml_entity_panel() over the canonical spine; this branch returns no rows so
    -- no second, divergent AML view can be rendered.
    rows := '[]'::jsonb;

  ELSIF _section = 'resilience' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('kind', 'arrangement', 'id', ra.id,
        'arrangement_type', ra.arrangement_type, 'provider_name', ra.provider_name,
        'criticality', ra.criticality, 'status', ra.status,
        'effective_from', ra.effective_from, 'last_assessed_at', ra.last_assessed_at) AS x,
        ra.created_at AS ord
      FROM public.resilience_arrangements ra WHERE ra.entity_id = _entity_id
      UNION ALL
      SELECT jsonb_build_object('kind', 'incident', 'id', ri.id, 'reference', ri.reference,
        'incident_type', ri.incident_type, 'severity', ri.severity,
        'occurred_at', ri.occurred_at, 'resolved_at', ri.resolved_at,
        'status', ri.status, 'summary', ri.summary), ri.created_at
      FROM public.resilience_incidents ri WHERE ri.entity_id = _entity_id
      ORDER BY ord DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'examinations' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', e.id, 'reference', e.reference, 'title', e.title,
        'examination_type', e.examination_type, 'stage', e.stage, 'risk_rating', e.risk_rating,
        'fieldwork_start', e.fieldwork_start, 'fieldwork_end', e.fieldwork_end,
        'closed_at', e.closed_at,
        'open_findings', (SELECT count(*) FROM public.supervisory_finding sf
          WHERE sf.examination_id = e.id
            AND public.supervisory_finding_can_read(sf) AND public.supervisory_finding_entity_scope_allows(u, sf.entity_id, sf.domain_code)
            AND lower(coalesce(sf.status,'')) NOT IN ('closed','withdrawn','superseded'))) AS x
      FROM public.examinations e WHERE e.entity_id = _entity_id
        -- only examinations the caller may read for this institution (DEF-E3-188)
        AND public.can_read_examination_in_domain(u, e.entity_id, e.domain_code)
      ORDER BY e.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'enforcement' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', ea.id, 'case_number', ea.case_number,
        'enforcement_type', ea.enforcement_type, 'status', ea.status,
        'date_opened', ea.date_opened, 'penalty_amount', ea.penalty_amount,
        'decision_outcome', ea.decision_outcome, 'closed_at', ea.closed_at) AS x
      FROM public.enforcement_actions ea WHERE ea.entity_id = _entity_id
      ORDER BY ea.date_opened DESC NULLS LAST LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'regulatory_requests' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', rr.id, 'request_number', rr.request_number,
        'status', rr.status, 'priority', rr.priority, 'summary', rr.summary,
        'submitted_at', rr.submitted_at, 'decided_at', rr.decided_at,
        'closed_at', rr.closed_at, 'change_set_id', rr.change_set_id) AS x
      FROM public.regulatory_requests rr WHERE rr.entity_id = _entity_id
      ORDER BY rr.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'correspondence' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', t.id, 'reference', t.reference, 'subject', t.subject,
        'channel', t.channel, 'direction', t.direction, 'status', t.status,
        'received_at', t.received_at, 'due_at', t.due_at, 'closed_at', t.closed_at) AS x
      FROM public.correspondence_threads t WHERE t.licensee_id = _entity_id
      ORDER BY COALESCE(t.last_message_at, t.created_at) DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'documents' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', d.id, 'file_name', d.file_name,
        'file_path', d.file_path, 'file_size', d.file_size, 'mime_type', d.mime_type,
        'uploaded_at', d.created_at) AS x
      FROM public.documents d
      WHERE d.entity_id = _entity_id
        AND (_as_of IS NULL OR d.created_at <= asof)
      ORDER BY d.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);

  ELSIF _section = 'provenance' THEN
    rows := COALESCE((SELECT jsonb_agg(x) FROM (
      SELECT jsonb_build_object('id', cs.id, 'change_set_number', cs.change_set_number,
        'origin_type', cs.origin_type, 'status', cs.status, 'summary', cs.summary,
        'effective_date', cs.effective_date, 'submitted_at', cs.submitted_at,
        'approved_at', cs.approved_at, 'applied_at', cs.applied_at) AS x
      FROM public.entity_change_sets cs WHERE cs.entity_id = _entity_id
      ORDER BY cs.created_at DESC LIMIT lim OFFSET off) s), '[]'::jsonb);
  END IF;

  RETURN jsonb_build_object('section', _section, 'allowed', true,
    'as_of', _as_of, 'limit', lim, 'offset', off, 'rows', rows);
END;
$function$;

CREATE OR REPLACE FUNCTION public.entity_license_summary(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH lic AS (
    SELECT l.* FROM public.licenses l
     WHERE l.application_id IN (SELECT a.id FROM public.applications a WHERE a.entity_id = _entity_id AND public.institution_in_scope(auth.uid(),_entity_id,'record'))
  )
  SELECT jsonb_build_object(
    'licences', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'license_id', l.id, 'license_number', l.license_number, 'license_type', l.license_type,
        'status', l.status, 'issued_at', l.issued_at, 'valid_from', l.valid_from, 'valid_until', l.valid_until,
        'open_matters', (SELECT count(*) FROM public.license_lifecycle_matters m
                          WHERE m.license_id = l.id AND m.status='open'),
        'open_conditions', (SELECT count(*) FROM public.license_conditions c
                             WHERE c.license_id = l.id AND c.status IN ('open','in_progress','evidence_due')),
        'outstanding_fees', (SELECT COALESCE(sum(f.amount),0) FROM public.license_fee_assessments f
                              WHERE f.license_id = l.id AND f.status IN ('due','paid')),
        'live_appeals', (SELECT count(*) FROM public.license_decision_appeals ap
                          WHERE ap.license_id = l.id AND ap.status NOT IN ('withdrawn','determined'))
      ) ORDER BY l.issued_at DESC) FROM lic l), '[]'::jsonb),
    'summary', COALESCE((SELECT jsonb_build_object(
        'total', count(*),
        'active', count(*) FILTER (WHERE status='active'),
        'suspended', count(*) FILTER (WHERE status='suspended'),
        'revoked', count(*) FILTER (WHERE status='revoked'),
        'expiring_90d', count(*) FILTER (WHERE valid_until IS NOT NULL
                          AND valid_until BETWEEN current_date AND current_date + 90))
      FROM lic), jsonb_build_object('total',0,'active',0,'suspended',0,'revoked',0,'expiring_90d',0))
  ) WHERE public.is_internal_staff_user(auth.uid());
$function$;

CREATE OR REPLACE FUNCTION public.entity_structure_can_view(_entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RETURN false; END IF;
  RETURN (
    public.sec_is_internal_user(v_uid)
    AND public.institution_in_scope(v_uid,_entity_id,'record')
    AND (
      public.has_permission(v_uid,'entity_membership','view')
      OR public.has_permission(v_uid,'license_management','view')
    )
  ) OR EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
    WHERE m.user_id = v_uid
      AND m.entity_id = _entity_id
      AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
  );
END $function$;

CREATE OR REPLACE FUNCTION public.license_verification_case_view(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'case', to_jsonb(c),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_verification_items i WHERE i.case_id = c.id), '[]'::jsonb)
         ) ORDER BY c.started_at DESC), '[]'::jsonb)
    FROM public.license_verification_cases c
   WHERE c.license_id = _license_id AND public.is_internal_staff_user(auth.uid()) AND public.license_case_in_scope(auth.uid(),_license_id);
$function$;

CREATE OR REPLACE FUNCTION public.license_variation_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'variation', to_jsonb(v),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_variation_items i WHERE i.variation_id = v.id), '[]'::jsonb)
         ) ORDER BY v.requested_at DESC), '[]'::jsonb)
    FROM public.license_variations v
   WHERE v.license_id = _license_id
     AND (NOT public.has_external_role(auth.uid())
          AND (public.is_internal_staff_user(auth.uid())
               OR (public.sec_is_internal_user(auth.uid())
                   AND public.has_permission(auth.uid(),'license_management','view')))
          AND public.can_read_license(auth.uid(), _license_id) AND public.license_case_in_scope(auth.uid(), _license_id));
$function$;

CREATE OR REPLACE FUNCTION public.license_decision_appeal_view(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'appeal', to_jsonb(ap),
           'decision', jsonb_build_object('id', d.id, 'reference', d.decision_reference,
             'decision_type', d.decision_type, 'decision', d.decision, 'decided_at', d.decided_at,
             'effective_date', d.effective_date, 'appeal_deadline', d.appeal_deadline,
             'appealable', d.appealable, 'rationale', d.rationale)
         ) ORDER BY ap.lodged_at DESC), '[]'::jsonb)
    FROM public.license_decision_appeals ap
    JOIN public.license_decisions d ON d.id = ap.decision_id
   WHERE ap.license_id = _license_id AND (NOT public.has_external_role(auth.uid())
          AND (public.is_internal_staff_user(auth.uid())
               OR (public.sec_is_internal_user(auth.uid())
                   AND public.has_permission(auth.uid(),'license_management','view')))
          AND public.can_read_license(auth.uid(), _license_id) AND public.license_case_in_scope(auth.uid(), _license_id));
$function$;

CREATE OR REPLACE FUNCTION public.license_appealable_decisions(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'id', d.id, 'reference', d.decision_reference, 'decision_type', d.decision_type,
           'decision', d.decision, 'decided_at', d.decided_at, 'appeal_deadline', d.appeal_deadline)
         ORDER BY d.decided_at DESC), '[]'::jsonb)
    FROM public.license_decisions d
   WHERE d.license_id = _license_id
     AND COALESCE(d.appealable,false)
     AND (d.appeal_deadline IS NULL OR d.appeal_deadline >= current_date)
     AND NOT EXISTS (SELECT 1 FROM public.license_decision_appeals a
                      WHERE a.decision_id = d.id AND a.status NOT IN ('withdrawn','determined'))
     AND (NOT public.has_external_role(auth.uid())
          AND (public.is_internal_staff_user(auth.uid())
               OR (public.sec_is_internal_user(auth.uid())
                   AND public.has_permission(auth.uid(),'license_management','view')))
          AND public.can_read_license(auth.uid(), _license_id) AND public.license_case_in_scope(auth.uid(), _license_id));
$function$;

CREATE OR REPLACE FUNCTION public.license_fee_ledger(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'assessments', COALESCE((SELECT jsonb_agg(to_jsonb(a) ORDER BY a.assessed_at DESC)
                               FROM public.license_fee_assessments a WHERE a.license_id = _license_id), '[]'::jsonb),
    'summary', COALESCE((SELECT jsonb_build_object(
                    'outstanding', count(*) FILTER (WHERE status IN ('due','paid')),
                    'outstanding_amount', COALESCE(sum(amount) FILTER (WHERE status IN ('due','paid')), 0),
                    'verified', count(*) FILTER (WHERE status='verified'),
                    'waived', count(*) FILTER (WHERE status='waived'))
                  FROM public.license_fee_assessments WHERE license_id = _license_id),
                 jsonb_build_object('outstanding',0,'outstanding_amount',0,'verified',0,'waived',0)),
    'gates', public.license_lifecycle_gates(_license_id, NULL)
  ) WHERE public.is_internal_staff_user(auth.uid()) AND public.license_case_in_scope(auth.uid(),_license_id);
$function$;

CREATE OR REPLACE FUNCTION public.entity_registry_search(_criteria jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  q text := btrim(COALESCE(_criteria->>'query',''));
  qn text := upper(regexp_replace(q, '[^A-Za-z0-9]', '', 'g'));
  lim int := LEAST(COALESCE((_criteria->>'limit')::int, 50), 200);
  ids uuid[]; v_all boolean; v_scope uuid[];
BEGIN
  IF NOT public.sec_has_permission(auth.uid(), 'licensee_management', 'view')
     AND NOT public.sec_has_permission(auth.uid(), 'entity_resolution', 'view') THEN
    RAISE EXCEPTION 'licensee_management.view or entity_resolution.view required' USING ERRCODE='42501';
  END IF;

  -- Duplicate resolution needs every institution; everyone else searches the institutions they may read.
  v_all := public.sec_has_permission(auth.uid(),'entity_resolution','view') OR public.institution_scope_open(auth.uid(),'record');
  v_scope := public.institution_scope_ids(auth.uid());
  SELECT array_agg(id) INTO ids FROM (
    SELECT l.id
    FROM public.licensees l
    LEFT JOIN public.organizations o ON o.party_id = l.party_id
    WHERE (v_all OR l.id = ANY(v_scope)) AND (q = ''
       OR l.name ILIKE '%'||q||'%'
       OR o.legal_name ILIKE '%'||q||'%'
       OR EXISTS (
         SELECT 1 FROM public.entity_identifiers ei
         WHERE ei.entity_id = l.id AND (qn <> '' AND ei.normalized_value = qn)
       )
       OR EXISTS (
         SELECT 1 FROM public.entity_licenses el
         JOIN public.licenses lic ON lic.id = el.license_id
         WHERE el.entity_id = l.id AND qn <> ''
           AND upper(regexp_replace(lic.license_number, '[^A-Za-z0-9]', '', 'g')) = qn
       )
       )
    ORDER BY l.name
    LIMIT lim
  ) s;

  RETURN COALESCE((
    SELECT jsonb_agg(public.entity_registry_entity_dto(x)) FROM unnest(COALESCE(ids,'{}'::uuid[])) x
  ), '[]'::jsonb);
END $function$;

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

CREATE OR REPLACE FUNCTION public.can_mutate_license(_user uuid, _license_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE h_id uuid; s_id uuid;
BEGIN
  IF _user IS NULL OR _license_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  SELECT holder_id, sector_id INTO h_id, s_id FROM public.licenses WHERE id = _license_id;
  IF NOT public.license_case_in_scope(_user,_license_id) THEN RETURN false; END IF;
  RETURN public.has_scoped_permission(_user, 'license_management', 'edit', h_id, s_id, NULL)
      OR public.has_scoped_permission(_user, 'license_management', 'workflow_action', h_id, s_id, NULL);
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_mutate_licensee(_user uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE s_id uuid;
BEGIN
  IF _user IS NULL OR _licensee_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  SELECT sector_id INTO s_id FROM public.licensees WHERE id = _licensee_id;
  IF NOT public.institution_in_scope(_user,_licensee_id,'case') THEN RETURN false; END IF;
  RETURN public.has_scoped_permission(_user, 'licensee_management', 'edit', _licensee_id, s_id, NULL);
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_read_licensee(_user uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  s_id uuid;
BEGIN
  IF _user IS NULL OR _licensee_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;

  SELECT sector_id INTO s_id FROM public.licensees WHERE id = _licensee_id;

  IF public.has_permission(_user, 'licensee_management', 'view_all_entities')
     OR public.has_permission(_user, 'license_management', 'view_all_entities')
  THEN
    RETURN true;
  END IF;

  IF NOT public.has_external_role(_user)
     -- A general role reaches institutions of the person's own regulators; a role naming institutions is explicit.
     AND (public.institution_in_scope(_user,_licensee_id,'record')
          OR public.user_scope_for(_user,'licensee_management','view')->>'scope' IN ('institution','assigned')
          OR public.user_scope_for(_user,'license_management','view')->>'scope' IN ('institution','assigned'))
     AND (
       public.has_scoped_permission(_user, 'licensee_management', 'view', _licensee_id, s_id, NULL)
       OR public.has_scoped_permission(_user, 'license_management', 'view', _licensee_id, s_id, NULL)
     )
  THEN
    RETURN true;
  END IF;

  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user AND p.licensee_id = _licensee_id) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.ppoc_entity_mappings m
             WHERE m.ppoc_user_id = _user AND m.licensee_id = _licensee_id AND m.is_active = true) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.licensees lc WHERE lc.id = _licensee_id
             AND (lc.lead_regulator_id = _user OR lc.regulator_officer_id = _user
                  OR lc.alternate_regulator_id = _user OR lc.assigned_supervisor_id = _user)) THEN RETURN true; END IF;
  -- Canonical supervision assignment register: an internal officer formally
  -- assigned to this entity can read it (scoped to that entity only).
  IF NOT public.has_external_role(_user)
     AND EXISTS (SELECT 1 FROM public.entity_supervision_assignments a
                  WHERE a.entity_id = _licensee_id
                    AND COALESCE(a.status,'active') = 'active'
                    AND (a.effective_to IS NULL OR a.effective_to > now())
                    AND _user IN (a.lead_supervisor_user_id, a.alternate_supervisor_user_id, a.supervisor_id))
  THEN
    RETURN true;
  END IF;
  RETURN false;
END;
$function$;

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

CREATE OR REPLACE FUNCTION public.licensee_read_all(_user uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _user IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user) THEN RETURN true; END IF;
  IF public.has_permission(_user, 'licensee_management', 'view_all_entities')
     OR public.has_permission(_user, 'license_management', 'view_all_entities') THEN
    RETURN true;
  END IF;
  IF public.has_external_role(_user) OR NOT public.institution_scope_open(_user,'record') THEN RETURN false; END IF;
  RETURN (public.has_permission(_user, 'licensee_management', 'view')
          AND public.user_scope_for(_user, 'licensee_management', 'view') ->> 'scope' = 'all')
      OR (public.has_permission(_user, 'license_management', 'view')
          AND public.user_scope_for(_user, 'license_management', 'view') ->> 'scope' = 'all');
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

CREATE OR REPLACE FUNCTION public.dms_can_view_document(_group_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.document_groups g
     WHERE g.id = _group_id
       AND auth.uid() IS NOT NULL
       AND CASE
         -- A disposed document is closed to everyone; only records staff see that it existed.
         WHEN g.disposition_status = 'disposed'
           THEN public.is_super_admin(auth.uid()) OR public.dms_has('manage_retention')
         ELSE
           public.is_super_admin(auth.uid())
           OR g.owner_id = auth.uid()
           OR (public.is_doc_staff(auth.uid())
               AND (COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
                    OR (g.confidentiality_classification = 'regulator_internal' AND public.dms_has('view_internal'))
                    OR (g.confidentiality_classification IN ('restricted','confidential','legal_privileged')
                        AND public.dms_has('view_restricted')))
               -- Institution scope: inside the officer's institutions, or (no institution yet / whole
               -- register) only with the document right meant for that.
               AND ((g.primary_entity_id IS NOT NULL AND public.can_read_licensee(auth.uid(), g.primary_entity_id)
                     AND (lower(COALESCE(g.source_module,'')) LIKE 'aml%' OR public.institution_in_scope(auth.uid(), g.primary_entity_id, 'case')))
                    OR (g.primary_entity_id IS NULL AND public.dms_has('view'))
                    OR public.dms_has('bulk_manage')))
           OR (g.primary_entity_id IS NOT NULL
               AND NOT public.is_doc_staff(auth.uid())
               AND COALESCE(g.confidentiality_classification,'entity') IN ('public','entity')
               AND public.can_current_user_access_licensee(g.primary_entity_id, NULL))
       END);
$function$;

CREATE OR REPLACE FUNCTION public.dms_actor_covers_entity(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _entity_id IS NOT NULL AND auth.uid() IS NOT NULL AND (
    public.can_current_user_access_licensee(_entity_id, NULL)
    OR (public.is_doc_staff(auth.uid()) AND public.can_read_licensee(auth.uid(), _entity_id) AND public.institution_in_scope(auth.uid(), _entity_id, 'case')));
$function$;

CREATE OR REPLACE FUNCTION public.correspondence_case_readable(_source_type text, _source_id uuid, _user_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_type text := lower(COALESCE(_source_type, ''));
BEGIN
  IF _source_id IS NULL THEN
    RETURN true; -- nothing linked; thread-level visibility governs
  END IF;
  IF _user_id IS NULL THEN RETURN false; END IF;

  IF v_type IN ('application', 'applications', 'registration', 'rfi', 'application_rfi') THEN
    RETURN public.can_read_application(_user_id, _source_id);
  ELSIF v_type IN ('complaint', 'complaints') THEN
    RETURN public.has_complaint_perm(_user_id, 'view')
        OR EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = _source_id);
  ELSIF v_type IN ('return', 'returns', 'compliance_return') THEN
    RETURN public.can_read_return_filed(_user_id, _source_id);
  ELSIF v_type IN ('enforcement', 'enforcement_action', 'enforcement_case') THEN
    RETURN public.can_read_enforcement(_user_id, _source_id);
  ELSIF v_type IN ('inspection', 'inspections') THEN
    RETURN public.can_read_inspection(_user_id, _source_id);
  ELSIF v_type IN ('licensee', 'entity') THEN
    RETURN public.can_read_licensee(_user_id, _source_id) AND public.institution_in_scope(_user_id, _source_id, 'case');
  ELSIF v_type IN ('license', 'licence') THEN
    RETURN public.can_read_license(_user_id, _source_id) AND public.license_case_in_scope(_user_id, _source_id);
  END IF;

  -- Unknown source types fall back to staff-only access
  RETURN public.is_internal_staff(_user_id);
EXCEPTION WHEN others THEN
  RETURN public.is_internal_staff(_user_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.sec_secure_document_readable(_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); top text; owner uuid; fu record; dv record; fs record;
BEGIN
  IF uid IS NULL OR _name IS NULL THEN RETURN false; END IF;
  IF public.dms_storage_path_disposed(_name) THEN RETURN false; END IF;  -- disposed: closed to everyone
  -- File check: a held-back file is closed to everyone; a file still waiting for its check (or whose
  -- check failed) can be read only by the person who uploaded it.
  SELECT f.scan_status, f.is_quarantined, f.uploaded_by INTO fs
    FROM public.file_uploads f WHERE f.file_path = _name ORDER BY f.created_at DESC LIMIT 1;
  IF FOUND THEN
    IF fs.is_quarantined OR fs.scan_status IN ('suspicious','infected','quarantined') THEN RETURN false; END IF;
    IF fs.scan_status NOT IN ('clean','legacy_unverified') AND fs.uploaded_by IS DISTINCT FROM uid THEN RETURN false; END IF;
  END IF;
  -- A registered document: released by its check, visible to the caller, and download right or owner.
  IF split_part(_name, '/', 2) = 'dms-ingest' THEN
    SELECT v.id, v.group_id, g.owner_id INTO dv
      FROM public.document_versions v JOIN public.document_groups g ON g.id = v.group_id
     WHERE v.storage_path = _name LIMIT 1;
    IF FOUND THEN
      RETURN public.dms_version_scan_clean(dv.id) AND public.dms_can_view_document(dv.group_id)
         AND (public.is_super_admin(uid) OR dv.owner_id = uid
              OR public.has_permission(uid, 'document_management', 'download'));
    END IF;
  END IF;
  top := split_part(_name, '/', 1);
  IF public.is_super_admin(uid) THEN RETURN true; END IF;
  IF top = uid::text THEN RETURN true; END IF;                 -- uploader
  IF NOT public.application_file_within_responsibility(uid,_name) OR NOT public.institution_file_within_scope(uid,_name) THEN RETURN false; END IF;
  IF public.is_internal_staff(uid) THEN                        -- staff by module authority
    -- Seeing every institution never opens other kinds of file.
    IF (public.has_permission(uid,'licensee_management','view_all_entities') AND EXISTS (SELECT 1 FROM public.file_uploads f WHERE f.file_path=_name
          AND lower(f.entity_type) IN ('licensee','entity','institution','license','licence')))
        OR public.has_permission(uid,'audit_management','view')
        OR public.has_permission(uid,'application_management','view')
        OR public.has_permission(uid,'complaint_management','view')
        OR public.has_permission(uid,'returns_management','view') THEN
      RETURN true;
    END IF;
    -- Institution's answer to an examination information request: readable by staff who may read that examination.
    IF split_part(_name, '/', 3) = 'examination_data_request'
       AND split_part(_name, '/', 4) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.examination_data_requests r
        JOIN public.examinations e ON e.id = r.examination_id
        WHERE r.id = split_part(_name, '/', 4)::uuid
          AND public.can_read_examination_in_domain(uid, e.entity_id, e.domain_code));
    END IF;
    RETURN false;
  END IF;
  IF top = 'registrations' THEN RETURN false; END IF;          -- registrants: separate owner policy
  -- External: metadata authority first.
  SELECT entity_type, entity_id INTO fu FROM public.file_uploads WHERE file_path = _name LIMIT 1;
  IF FOUND AND fu.entity_type = 'application' AND fu.entity_id ~ '^[0-9a-f-]{36}$' THEN
    RETURN public.external_can_access_application(uid, fu.entity_id::uuid, 'can_view');
  END IF;
  -- External: same organisation as the uploader (canonical entity membership).
  IF top !~ '^[0-9a-f-]{36}$' THEN RETURN false; END IF;
  owner := top::uuid;
  RETURN EXISTS (SELECT 1 FROM public.external_user_entity_ids(uid) a
                 JOIN public.external_user_entity_ids(owner) b ON a = b);
END $function$;

-- Lists
DROP POLICY licensees_read ON public.licensees;
CREATE POLICY licensees_read ON public.licensees FOR SELECT TO authenticated USING ((SELECT public.licensee_read_all((SELECT auth.uid()))) OR id=ANY((SELECT public.licensee_read_ids((SELECT auth.uid())))::uuid[]) OR public.can_read_licensee((SELECT auth.uid()),id));
DROP POLICY licenses_read ON public.licenses;
CREATE POLICY licenses_read ON public.licenses FOR SELECT TO authenticated USING ((SELECT public.license_read_all((SELECT auth.uid()))) OR id=ANY((SELECT public.license_read_ids((SELECT auth.uid())))::uuid[]) OR public.can_read_license((SELECT auth.uid()),id));

-- Licence case files: the regulator applies whatever other right opened them
CREATE POLICY staff_regulator_scope ON public.license_actions AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_conditions AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_condition_evidence AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_renewals AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_decisions AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_lifecycle_matters AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_matter_notices AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_matter_representations AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_variations AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_decision_appeals AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_fee_assessments AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_verification_cases AS RESTRICTIVE FOR ALL TO authenticated USING (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]))) WITH CHECK (((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[])));
CREATE POLICY staff_regulator_scope ON public.license_terms AS RESTRICTIVE FOR SELECT TO authenticated USING ((SELECT public.institution_scope_open((SELECT auth.uid()),'record')) OR license_id=ANY((SELECT public.license_scope_ids((SELECT auth.uid())))::uuid[]));
CREATE POLICY staff_regulator_scope ON public.license_variation_items AS RESTRICTIVE FOR ALL TO authenticated USING (EXISTS(SELECT 1 FROM public.license_variations v WHERE v.id=variation_id));
CREATE POLICY staff_regulator_scope ON public.license_verification_items AS RESTRICTIVE FOR ALL TO authenticated USING (EXISTS(SELECT 1 FROM public.license_verification_cases c WHERE c.id=case_id));

-- Institution satellite records
CREATE POLICY staff_regulator_scope ON public.entity_appointments AS RESTRICTIVE FOR SELECT TO authenticated USING ((SELECT public.institution_scope_open((SELECT auth.uid()),'record')) OR entity_id=ANY((SELECT public.institution_scope_ids((SELECT auth.uid())))::uuid[]));
CREATE POLICY staff_regulator_scope ON public.entity_change_sets AS RESTRICTIVE FOR SELECT TO authenticated USING ((SELECT public.institution_scope_open((SELECT auth.uid()),'record')) OR entity_id=ANY((SELECT public.institution_scope_ids((SELECT auth.uid())))::uuid[]));
CREATE POLICY staff_regulator_scope ON public.entity_supervision_assignments AS RESTRICTIVE FOR SELECT TO authenticated USING ((SELECT public.institution_scope_open((SELECT auth.uid()),'record')) OR entity_id=ANY((SELECT public.institution_scope_ids((SELECT auth.uid())))::uuid[]));
CREATE POLICY staff_regulator_scope ON public.entity_relationships AS RESTRICTIVE FOR SELECT TO authenticated USING ((SELECT public.institution_scope_open((SELECT auth.uid()),'record')) OR entity_id=ANY((SELECT public.institution_scope_ids((SELECT auth.uid())))::uuid[]));
CREATE POLICY staff_regulator_scope ON public.entity_user_memberships AS RESTRICTIVE FOR SELECT TO authenticated USING ((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR entity_id=ANY((SELECT public.institution_scope_ids((SELECT auth.uid())))::uuid[]) OR user_id=(SELECT auth.uid()));
CREATE POLICY staff_regulator_scope ON public.entity_user_access_requests AS RESTRICTIVE FOR SELECT TO authenticated USING ((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR entity_id=ANY((SELECT public.institution_scope_ids((SELECT auth.uid())))::uuid[]));
CREATE POLICY staff_regulator_scope ON public.entity_user_access AS RESTRICTIVE FOR SELECT TO authenticated USING ((SELECT public.institution_scope_open((SELECT auth.uid()),'case')) OR entity_id=ANY((SELECT public.institution_scope_ids((SELECT auth.uid())))::uuid[]) OR user_id=(SELECT auth.uid()));
CREATE POLICY staff_regulator_scope ON public.entity_change_items AS RESTRICTIVE FOR SELECT TO authenticated USING (EXISTS(SELECT 1 FROM public.entity_change_sets c WHERE c.id=change_set_id));
CREATE POLICY staff_regulator_scope ON public.entity_user_access_request_events AS RESTRICTIVE FOR SELECT TO authenticated USING (EXISTS(SELECT 1 FROM public.entity_user_access_requests r WHERE r.id=request_id));

-- Files
CREATE POLICY staff_regulator_scope_certificates ON storage.objects AS RESTRICTIVE FOR SELECT TO authenticated USING (bucket_id<>'license-certificates' OR NOT public.is_internal_staff((SELECT auth.uid())) OR public.institution_scope_open((SELECT auth.uid()),'record') OR public.license_case_in_scope((SELECT auth.uid()),public.safe_uuid(split_part(name,'/',1))));
CREATE POLICY staff_regulator_scope_access_letters ON storage.objects AS RESTRICTIVE FOR SELECT TO authenticated USING (bucket_id<>'entity-access-requests' OR public.institution_in_scope((SELECT auth.uid()),public.safe_uuid(split_part(name,'/',1)),'case'));
CREATE POLICY staff_regulator_scope_change_evidence ON storage.objects AS RESTRICTIVE FOR SELECT TO authenticated USING (bucket_id<>'entity-change-evidence' OR public.institution_in_scope((SELECT auth.uid()),public.safe_uuid(split_part(name,'/',1)),'case'));

-- Write guards
CREATE TRIGGER license_regulator_guard BEFORE UPDATE OR DELETE ON public.licenses FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_conditions FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_renewals FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_decisions FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_lifecycle_matters FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_matter_notices FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_matter_representations FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_variations FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_decision_appeals FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_fee_assessments FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER license_regulator_guard BEFORE INSERT OR UPDATE OR DELETE ON public.license_verification_cases FOR EACH ROW EXECUTE FUNCTION public.trg_license_regulator_guard();
CREATE TRIGGER institution_regulator_guard BEFORE UPDATE ON public.licensees FOR EACH ROW EXECUTE FUNCTION public.trg_institution_regulator_guard();
CREATE TRIGGER institution_regulator_guard BEFORE INSERT OR UPDATE ON public.entity_identifiers FOR EACH ROW EXECUTE FUNCTION public.trg_institution_regulator_guard();
CREATE TRIGGER institution_regulator_guard BEFORE INSERT OR UPDATE ON public.entity_change_sets FOR EACH ROW EXECUTE FUNCTION public.trg_institution_regulator_guard();

-- Routines that trust their caller: only other server routines may run them
REVOKE EXECUTE ON FUNCTION public.entity_attach_license(uuid,uuid,boolean,text), public.entity_create_local(text,jsonb,uuid,text,text,uuid), public.entity_resolution_finalise(uuid,text,uuid,uuid,uuid,text) FROM PUBLIC, anon, authenticated;

REVOKE EXECUTE ON FUNCTION public.trg_license_regulator_guard(), public.trg_institution_regulator_guard() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.institution_staff_regulators(uuid), public.institution_regulator_ids(uuid), public.license_regulator_of(uuid), public.institution_scope_open(uuid,text), public.institution_scope_ids(uuid), public.institution_in_scope(uuid,uuid,text), public.license_case_in_scope(uuid,uuid), public.license_scope_ids(uuid), public.licensee_read_ids(uuid), public.license_read_ids(uuid), public.institution_scope_require(uuid,text), public.license_scope_require(uuid), public.e360_section_in_scope(uuid,uuid,text), public.institution_file_within_scope(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.institution_staff_regulators(uuid), public.institution_regulator_ids(uuid), public.license_regulator_of(uuid), public.institution_scope_open(uuid,text), public.institution_scope_ids(uuid), public.institution_in_scope(uuid,uuid,text), public.license_case_in_scope(uuid,uuid), public.license_scope_ids(uuid), public.licensee_read_ids(uuid), public.license_read_ids(uuid), public.institution_scope_require(uuid,text), public.license_scope_require(uuid), public.e360_section_in_scope(uuid,uuid,text), public.institution_file_within_scope(uuid,text) TO authenticated, service_role;
