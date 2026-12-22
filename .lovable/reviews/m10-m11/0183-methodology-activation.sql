-- Methodology activation: allowed only with a current independent approval; capability mirrors the server rule.
CREATE OR REPLACE FUNCTION public.supervisory_methodology_action_capabilities(_methodology_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _m record;
  _manage_perm text;
  _approve_perm text;
  _domain_registered boolean := false;
  _super boolean;
  _can_manage_domain boolean := false;
  _can_manage_regulator boolean := false;
  _can_approve_regulator boolean := false;
  _adoption_targets int := 0;
  _independent_approval boolean := false;
  _out jsonb;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO _m FROM supervisory_methodology WHERE id = _methodology_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Methodology not found or not visible' USING ERRCODE = '42501';
  END IF;

  SELECT true, manage_config_permission, methodology_approval_permission
    INTO _domain_registered, _manage_perm, _approve_perm
    FROM supervisory_domain_authority WHERE domain_code = _m.domain_code;

  _super := is_super_admin(_uid);

  -- Domain configuration authority (mirrors supervisory_domain_require_manage).
  IF COALESCE(_domain_registered, false) THEN
    _can_manage_domain := _super
      OR (_manage_perm IS NOT NULL
          AND has_permission(_uid, split_part(_manage_perm, '.', 1), split_part(_manage_perm, '.', 2)));
  END IF;

  -- Configuration authority for THIS version's regulator
  -- (mirrors supervisory_domain_require_manage_for_regulator).
  IF _can_manage_domain THEN
    _can_manage_regulator := _super
      OR (_m.regulator_id IS NULL AND _manage_perm IS NOT NULL
          AND has_permission(_uid, split_part(_manage_perm, '.', 1), split_part(_manage_perm, '.', 2)))
      OR (_m.regulator_id IS NOT NULL AND _manage_perm IS NOT NULL
          AND user_has_regulator_authority(_uid, split_part(_manage_perm, '.', 1),
                                           split_part(_manage_perm, '.', 2), _m.regulator_id));
  END IF;

  -- Substantive methodology approval authority. NO super-administrator escape
  -- (mirrors supervisory_methodology_require_regulator_approval).
  IF _approve_perm IS NOT NULL THEN
    _can_approve_regulator := user_has_regulator_authority(
      _uid, split_part(_approve_perm, '.', 1), split_part(_approve_perm, '.', 2), _m.regulator_id);
  END IF;

  IF _m.origin = 'MIPL_REFERENCE' AND _can_manage_domain THEN
    SELECT count(*) INTO _adoption_targets FROM regulators r
     WHERE _super
        OR (_manage_perm IS NOT NULL
            AND user_has_regulator_authority(_uid, split_part(_manage_perm, '.', 1),
                                              split_part(_manage_perm, '.', 2), r.id));
  END IF;

  SELECT EXISTS (SELECT 1 FROM supervisory_methodology_regulator_approval a
                  WHERE a.methodology_id = _m.id AND a.is_current AND a.decision = 'APPROVED'
                    AND a.decided_by IS NOT NULL
                    AND a.decided_by IS DISTINCT FROM _m.created_by
                    AND a.decided_by IS DISTINCT FROM _m.reviewed_by)
    INTO _independent_approval;

  _out := jsonb_build_object(
    'methodology_id', _m.id,
    'status', _m.status,
    'origin', _m.origin,
    'domain_code', _m.domain_code,
    'is_platform_administrator', _super,

    'can_edit', jsonb_build_object(
      'allowed', _can_manage_regulator AND _m.status IN ('DRAFT', 'REVIEW'),
      'reason', CASE
        WHEN NOT COALESCE(_domain_registered, false)
          THEN 'No configuration authority is registered for this supervisory domain.'
        WHEN NOT _can_manage_domain
          THEN 'You do not hold methodology configuration authority for this domain.'
        WHEN NOT _can_manage_regulator
          THEN 'You do not hold configuration authority for this version''s regulator.'
        WHEN _m.status NOT IN ('DRAFT', 'REVIEW')
          THEN 'Only a draft or in-review version can be edited.'
        ELSE NULL END),

    'can_adopt', jsonb_build_object(
      'allowed', _m.origin = 'MIPL_REFERENCE' AND _can_manage_domain AND _adoption_targets > 0,
      'reason', CASE
        WHEN _m.origin <> 'MIPL_REFERENCE'
          THEN 'Only a MIPL reference template can be adopted.'
        WHEN NOT _can_manage_domain
          THEN 'You do not hold methodology configuration authority for this domain.'
        WHEN _adoption_targets = 0
          THEN 'You hold no regulator within your configuration scope to adopt for.'
        ELSE NULL END,
      'target_count', _adoption_targets),

    'can_submit_review', jsonb_build_object(
      'allowed', _can_manage_regulator AND _m.status = 'DRAFT',
      'reason', CASE
        WHEN NOT _can_manage_regulator
          THEN 'You do not hold configuration authority for this version''s regulator.'
        WHEN _m.status <> 'DRAFT'
          THEN 'Only a DRAFT version can be submitted for review.'
        ELSE NULL END),

    'can_return_to_draft', jsonb_build_object(
      'allowed', _can_manage_regulator AND _m.status = 'REVIEW',
      'reason', CASE
        WHEN NOT _can_manage_regulator
          THEN 'You do not hold configuration authority for this version''s regulator.'
        WHEN _m.status <> 'REVIEW'
          THEN 'Only a version in REVIEW can be returned to draft.'
        ELSE NULL END),

    'can_approve', jsonb_build_object(
      'allowed', _m.status = 'REVIEW'
                 AND _m.origin <> 'MIPL_REFERENCE'
                 AND _approve_perm IS NOT NULL
                 AND _can_approve_regulator
                 AND _m.created_by IS DISTINCT FROM _uid
                 AND _m.reviewed_by IS DISTINCT FROM _uid,
      'reason', CASE
        WHEN _m.origin = 'MIPL_REFERENCE'
          THEN 'A MIPL reference template cannot be approved in place. A regulator must adopt it first.'
        WHEN _m.status <> 'REVIEW'
          THEN 'Only a version in REVIEW can be approved.'
        WHEN _approve_perm IS NULL
          THEN 'No methodology approval authority is registered for this supervisory domain.'
        WHEN _m.created_by = _uid
          THEN 'You prepared this version and cannot approve it.'
        WHEN _m.reviewed_by = _uid
          THEN 'You submitted this version for review and cannot approve it.'
        WHEN NOT _can_approve_regulator
          THEN 'You do not hold methodology approval authority for this regulator. Assessment approval and platform administration do not substitute.'
        ELSE NULL END,
      'requires_rationale', true),

    'can_activate', jsonb_build_object(
      'allowed', _m.status = 'APPROVED' AND _m.origin <> 'MIPL_REFERENCE' AND _can_manage_regulator AND _independent_approval,
      'reason', CASE
        WHEN _m.origin = 'MIPL_REFERENCE'
          THEN 'A MIPL reference template cannot be activated. A regulator must adopt it first.'
        WHEN _m.status <> 'APPROVED'
          THEN 'Only an APPROVED version can be activated.'
        WHEN NOT _independent_approval
          THEN 'No current approval by an officer other than the author and the submitter is recorded for this version.'
        WHEN NOT _can_manage_regulator
          THEN 'You do not hold configuration authority for this version''s regulator.'
        ELSE NULL END,
      'requires_rationale', true),

    'can_create_version', jsonb_build_object(
      'allowed', _can_manage_regulator AND _m.origin <> 'MIPL_REFERENCE' AND _m.status IN ('APPROVED','ACTIVE','SUPERSEDED'),
      'reason', CASE
        WHEN _m.origin = 'MIPL_REFERENCE'
          THEN 'A MIPL reference template is adopted, not versioned in place.'
        WHEN NOT _can_manage_regulator
          THEN 'You do not hold configuration authority for this version''s regulator.'
        WHEN _m.status NOT IN ('APPROVED','ACTIVE','SUPERSEDED')
          THEN 'A new version is started from an approved, active or superseded version.'
        ELSE NULL END),

    'maker_checker', jsonb_build_object(
      'author_id', _m.created_by,
      'author_name', app_actor_display_name(_m.created_by),
      'submitted_by', _m.reviewed_by,
      'submitted_by_name', app_actor_display_name(_m.reviewed_by),
      'submitted_at', _m.reviewed_at,
      'actor_is_author', _m.created_by IS NOT DISTINCT FROM _uid,
      'actor_is_submitter', _m.reviewed_by IS NOT DISTINCT FROM _uid)
  );

  RETURN _out;
END
$function$;

CREATE OR REPLACE FUNCTION public.supervisory_methodology_lifecycle(_methodology_id uuid, _to_status text, _rationale text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _row public.supervisory_methodology; _allowed boolean; _to text; _perm text;
        _approval uuid; _val jsonb; _block int;
BEGIN
  _to := upper(COALESCE(_to_status,''));
  SELECT * INTO _row FROM public.supervisory_methodology WHERE id = _methodology_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'not_found: methodology' USING ERRCODE = '22023'; END IF;

  _uid := public.supervisory_methodology_require_manage(_methodology_id);

  _allowed := CASE _row.status
    WHEN 'DRAFT'    THEN _to = 'REVIEW'
    WHEN 'REVIEW'   THEN _to IN ('APPROVED','DRAFT')
    WHEN 'APPROVED' THEN _to = 'ACTIVE'
    WHEN 'ACTIVE'   THEN _to = 'RETIRED'
    ELSE false END;
  IF NOT _allowed THEN
    RAISE EXCEPTION 'transition_not_permitted: % -> %', _row.status, _to USING ERRCODE = '22023'; END IF;

  IF _to IN ('APPROVED','RETIRED') AND length(btrim(COALESCE(_rationale,''))) < 10 THEN
    RAISE EXCEPTION 'a rationale of at least 10 characters is required' USING ERRCODE = '22023'; END IF;

  -- Structural readiness is enforced by the server, not by a disabled button.
  IF _to IN ('REVIEW','APPROVED') THEN
    _val := public.supervisory_methodology_validate(_methodology_id);
    _block := COALESCE((_val->>'blocking_count')::int, 0);
    IF _block > 0 THEN
      RAISE EXCEPTION 'validation_blocked: % blocking structural finding(s) must be resolved before % (%)',
        _block, _to,
        (SELECT string_agg(DISTINCT x->>'code', ', ') FROM jsonb_array_elements(_val->'findings') x
          WHERE x->>'severity' = 'BLOCKING')
        USING ERRCODE = '22023';
    END IF;
  END IF;

  IF _to IN ('APPROVED','ACTIVE') AND _row.origin = 'MIPL_REFERENCE' THEN
    RAISE EXCEPTION 'reference_template_not_adoptable_in_place: % % is a MIPL reference template; a regulator must adopt it through supervisory_methodology_adopt_reference before it can be approved or activated',
      _row.code, _row.version USING ERRCODE = '42501';
  END IF;

  IF _to = 'APPROVED' THEN
    PERFORM public.supervisory_methodology_require_regulator_approval(_methodology_id);
    SELECT methodology_approval_permission INTO _perm
      FROM public.supervisory_domain_authority WHERE domain_code = _row.domain_code;

    IF _row.created_by = _uid THEN
      RAISE EXCEPTION 'not_authorized: the author of a methodology version cannot approve it'
        USING ERRCODE = '42501'; END IF;
    IF _row.reviewed_by IS NOT NULL AND _row.reviewed_by = _uid THEN
      RAISE EXCEPTION 'not_authorized: the reviewer who submitted this version cannot also approve it'
        USING ERRCODE = '42501'; END IF;

    UPDATE public.supervisory_methodology_regulator_approval
       SET is_current = false, updated_at = now()
     WHERE methodology_id = _methodology_id AND is_current;

    INSERT INTO public.supervisory_methodology_regulator_approval(
      methodology_id, regulator_id, decision, authority_permission,
      submitted_by, decided_by, rationale, is_current)
    VALUES (_methodology_id, _row.regulator_id, 'APPROVED', _perm,
            _row.reviewed_by, _uid, btrim(_rationale), true)
    RETURNING id INTO _approval;
  END IF;

  IF _to = 'ACTIVE' THEN
    SELECT id INTO _approval FROM public.supervisory_methodology_regulator_approval
     WHERE methodology_id = _methodology_id AND is_current AND decision = 'APPROVED';
    IF _approval IS NULL THEN
      RAISE EXCEPTION 'activation_refused: no current regulator approval is recorded for % %',
        _row.code, _row.version USING ERRCODE = '42501'; END IF;
    IF NOT EXISTS (SELECT 1 FROM public.supervisory_methodology_regulator_approval a
                    WHERE a.id = _approval AND a.decided_by IS NOT NULL
                      AND a.decided_by IS DISTINCT FROM _row.created_by
                      AND a.decided_by IS DISTINCT FROM _row.reviewed_by) THEN
      RAISE EXCEPTION 'activation_refused: independent_approval_required: % % has no current approval by an officer other than its author and submitter',
        _row.code, _row.version USING ERRCODE = '42501'; END IF;
    IF length(btrim(COALESCE(_rationale,''))) < 10 THEN
      RAISE EXCEPTION 'a rationale of at least 10 characters is required' USING ERRCODE = '22023'; END IF;

    UPDATE public.supervisory_methodology
       SET status = 'SUPERSEDED', effective_to = COALESCE(effective_to, current_date), updated_at = now()
     WHERE domain_code = _row.domain_code
       AND COALESCE(sector_id::text,'*') = COALESCE(_row.sector_id::text,'*')
       AND COALESCE(regulator_id::text,'*') = COALESCE(_row.regulator_id::text,'*')
       AND status = 'ACTIVE' AND id <> _methodology_id;
  END IF;

  UPDATE public.supervisory_methodology SET
    status = _to,
    reviewed_by  = CASE WHEN _to = 'REVIEW'   THEN _uid ELSE reviewed_by END,
    reviewed_at  = CASE WHEN _to = 'REVIEW'   THEN now() ELSE reviewed_at END,
    approved_by  = CASE WHEN _to = 'APPROVED' THEN _uid ELSE approved_by END,
    approved_at  = CASE WHEN _to = 'APPROVED' THEN now() ELSE approved_at END,
    activated_at = CASE WHEN _to = 'ACTIVE'   THEN now() ELSE activated_at END,
    retired_at   = CASE WHEN _to = 'RETIRED'  THEN now() ELSE retired_at END,
    effective_from = CASE WHEN _to = 'ACTIVE' THEN COALESCE(effective_from, current_date) ELSE effective_from END,
    updated_at = now()
  WHERE id = _methodology_id;

  INSERT INTO public.supervisory_methodology_event(methodology_id, event_type, from_status, to_status, rationale, actor_id, detail)
  VALUES (_methodology_id, 'LIFECYCLE', _row.status, _to, btrim(_rationale), _uid,
          jsonb_build_object('regulator_approval_id', _approval, 'authority_permission', _perm));

  RETURN jsonb_build_object('id', _methodology_id, 'status', _to, 'regulator_approval_id', _approval);
END $function$;
