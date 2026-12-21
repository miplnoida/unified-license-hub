
-- Decision 5: a narrow application search for Fit & Proper case initiation.
CREATE OR REPLACE FUNCTION public.fp_application_link_allowed(_user uuid, _application_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
  SELECT EXISTS (
    SELECT 1 FROM public.applications a
     WHERE a.id = _application_id
       AND COALESCE(a.status,'') NOT IN ('approved','rejected','draft','cancelled','withdrawn')
       AND (public.is_super_admin(_user)
            OR public.can_read_application(_user, a.id)
            OR (public.has_permission(_user,'fit_and_proper_initiation','initiate_assessment')
                AND a.regulator_id IS NOT NULL
                AND a.regulator_id = ANY (public.sec_user_regulators(_user)))));
$f$;
REVOKE ALL ON FUNCTION public.fp_application_link_allowed(uuid, uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.fp_application_search(_q text, _limit integer DEFAULT 10)
RETURNS TABLE(id uuid, application_number text, license_type text, status text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
DECLARE _uid uuid := auth.uid(); _term text := btrim(COALESCE(_q,''));
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_initiation','initiate_assessment');
  IF length(_term) < 2 THEN RETURN; END IF;
  _term := replace(replace(replace(_term, '\', '\\'), '%', '\%'), '_', '\_');
  RETURN QUERY
    SELECT a.id, a.application_number::text, a.license_type::text, a.status::text
      FROM public.applications a
     WHERE a.application_number ILIKE '%' || _term || '%'
       AND public.fp_application_link_allowed(_uid, a.id)
     ORDER BY a.application_number
     LIMIT LEAST(GREATEST(COALESCE(_limit, 10), 1), 25);
END $f$;
REVOKE ALL ON FUNCTION public.fp_application_search(text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_application_search(text, integer) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.fp_assessment_initiate_for_application(_individual_id uuid, _application_ref text, _declaration_data jsonb DEFAULT '{}'::jsonb, _role_id uuid DEFAULT NULL::uuid, _licensee_id uuid DEFAULT NULL::uuid, _role_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _ref text := btrim(COALESCE(_application_ref, ''));
  _app record;
  _created jsonb;
  _assessment_id uuid;
  _link_id uuid;
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_initiation','initiate_assessment');

  IF _ref = '' THEN
    RAISE EXCEPTION 'application reference is required' USING ERRCODE = '22023';
  END IF;

  SELECT a.id, a.application_number, a.regulator_id, a.status
    INTO _app
    FROM public.applications a
   WHERE a.application_number = _ref
      OR (_ref ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' AND a.id = _ref::uuid)
   LIMIT 1;

  -- One answer for "does not exist" and "not yours to see".
  IF _app.id IS NULL OR NOT (public.can_read_application(_uid, _app.id)
                            OR public.fp_application_link_allowed(_uid, _app.id)) THEN
    RAISE EXCEPTION 'application % was not found', _ref USING ERRCODE = '22023';
  END IF;
  IF _app.status IN ('approved','rejected','draft','cancelled','withdrawn') THEN
    RAISE EXCEPTION 'application % is % and cannot take a new fit and proper case', _app.application_number, _app.status
      USING ERRCODE = '22023';
  END IF;

  _created := public.fp_assessment_initiate(
    _individual_id,
    'initial',
    COALESCE(_declaration_data, '{}'::jsonb)
      || jsonb_build_object('linked_application_id', _app.application_number),
    _role_id,
    _licensee_id,
    _app.regulator_id);
  _assessment_id := (_created->>'id')::uuid;

  INSERT INTO public.application_fp_links (application_id, assessment_id, role_note, is_required, linked_by)
  VALUES (_app.id, _assessment_id, NULLIF(btrim(COALESCE(_role_note, '')), ''), true, _uid)
  RETURNING id INTO _link_id;

  PERFORM public.fp_audit_event(
    'fp.assessment.application_linked', 'fp_assessment', _assessment_id, NULL,
    jsonb_build_object('application_id', _app.id, 'application_number', _app.application_number, 'link_id', _link_id),
    jsonb_build_object('individual_id', _individual_id, 'assessment_id', _assessment_id, 'application_id', _app.id),
    NULL, 'CREATE');

  RETURN _created || jsonb_build_object('application_id', _app.id, 'application_link_id', _link_id);
END;
$function$;
CREATE OR REPLACE FUNCTION public.fp_committee_create(_name text, _quorum integer, _approval_threshold_pct numeric, _description text DEFAULT NULL::text, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _row record; _uid uuid := auth.uid(); _regs uuid[];
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_committee','create');
  -- A committee always belongs to a regulator the creator is authorised for.
  IF _uid IS NOT NULL AND NOT public.is_super_admin(_uid) THEN
    _regs := public.sec_user_regulators(_uid);
    IF _regulator_id IS NULL AND cardinality(_regs) = 1 THEN _regulator_id := _regs[1]; END IF;
    IF _regulator_id IS NULL THEN
      RAISE EXCEPTION 'choose the regulator this committee belongs to' USING ERRCODE='22023';
    END IF;
    IF NOT (_regulator_id = ANY (_regs)) THEN
      RAISE EXCEPTION 'this regulator is outside your authorised scope' USING ERRCODE='42501';
    END IF;
  END IF;
  IF COALESCE(btrim(_name),'') = '' THEN
    RAISE EXCEPTION 'committee name is required' USING ERRCODE='22023';
  END IF;
  IF _quorum IS NULL OR _quorum < 1 THEN
    RAISE EXCEPTION 'quorum must be at least 1' USING ERRCODE='22023';
  END IF;
  IF _approval_threshold_pct IS NULL OR _approval_threshold_pct <= 0 OR _approval_threshold_pct > 100 THEN
    RAISE EXCEPTION 'approval threshold must be between 1 and 100 percent' USING ERRCODE='22023';
  END IF;

  INSERT INTO public.fp_committees (name, description, regulator_id, quorum, approval_threshold_pct, is_active)
  VALUES (btrim(_name), NULLIF(btrim(COALESCE(_description,'')),''), _regulator_id,
          _quorum, _approval_threshold_pct, true)
  RETURNING * INTO _row;

  PERFORM public.fp_audit_event(
    'fp.committee.created','fp_committee',_row.id, NULL,
    jsonb_build_object('name',_row.name,'quorum',_quorum,'approval_threshold_pct',_approval_threshold_pct,
                       'regulator_id',_regulator_id),
    jsonb_build_object('committee_id',_row.id),NULL,'CREATE');
  RETURN to_jsonb(_row);
END; $function$;
CREATE OR REPLACE FUNCTION public.fp_committee_member_add(_committee_id uuid, _user_id uuid, _member_role text DEFAULT 'member'::text, _vote_weight numeric DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _row record;
BEGIN
  PERFORM public.enforce_permission('fit_and_proper_committee','edit');
  IF _vote_weight IS NULL OR _vote_weight <= 0 THEN
    RAISE EXCEPTION 'vote weight must be greater than zero' USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.fp_committees WHERE id = _committee_id) THEN
    RAISE EXCEPTION 'committee not found' USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = _user_id) THEN
    RAISE EXCEPTION 'user not found' USING ERRCODE='22023';
  END IF;
  IF NOT public.fp_is_staff(_user_id) THEN
    RAISE EXCEPTION 'only internal staff can sit on a committee' USING ERRCODE='22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_committees c
              WHERE c.id = _committee_id AND c.regulator_id IS NOT NULL
                AND NOT public.fp_staff_covers(_user_id, ARRAY[c.regulator_id], false)) THEN
    RAISE EXCEPTION 'this person is not authorised for the committee''s regulator' USING ERRCODE='22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.fp_committee_members
              WHERE committee_id = _committee_id AND user_id = _user_id AND is_active) THEN
    RAISE EXCEPTION 'user is already an active member of this committee' USING ERRCODE='22023';
  END IF;

  INSERT INTO public.fp_committee_members (committee_id, user_id, member_role, vote_weight, is_active)
  VALUES (_committee_id, _user_id, COALESCE(NULLIF(btrim(_member_role),''),'member'), _vote_weight, true)
  RETURNING * INTO _row;

  PERFORM public.fp_audit_event(
    'fp.committee.member_added','fp_committee',_committee_id, NULL,
    jsonb_build_object('member_id',_row.id,'user_id',_user_id,'member_role',_row.member_role,
                       'vote_weight',_vote_weight),
    jsonb_build_object('committee_id',_committee_id),NULL,'CREATE');
  RETURN to_jsonb(_row);
END; $function$;

-- Decision 6: Fit & Proper Supervisors create committees (they already manage them).
INSERT INTO public.sec_role_permissions (role_id, permission_id)
SELECT r.id, p.id
  FROM public.sec_roles r
  JOIN public.sec_modules m ON m.key = 'fit_and_proper_committee'
  JOIN public.sec_permissions p ON p.module_id = m.id AND p.key = 'create'
 WHERE r.key = 'fit_proper_supervisor'
   AND NOT EXISTS (SELECT 1 FROM public.sec_role_permissions x WHERE x.role_id = r.id AND x.permission_id = p.id);

