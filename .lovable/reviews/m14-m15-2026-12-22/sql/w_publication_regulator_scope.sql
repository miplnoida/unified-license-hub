-- Publication steps are limited to officers whose regulator scope covers the institution.
CREATE OR REPLACE FUNCTION public.enforcement_publication_action(_case_id uuid, _action text, _payload jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_case enforcement_actions;
  v_act text := upper(coalesce(_action, ''));
  v_summary text := nullif(btrim(_payload->>'public_summary'), '');
  v_note text := nullif(btrim(_payload->>'note'), '');
  v_new text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_case FROM enforcement_actions WHERE id = _case_id FOR UPDATE;
  IF v_case.id IS NULL THEN
    RAISE EXCEPTION 'Enforcement case not found' USING ERRCODE = 'P0002';
  END IF;
  IF NOT public.can_read_enforcement(v_uid, v_case.entity_id) THEN
    RAISE EXCEPTION 'You are not authorised for this enforcement case' USING ERRCODE = '42501';
  END IF;
  -- Regulator scope: a cross-entity view right never reaches another regulator's case.
  IF NOT public.sec_actor_covers_entity(v_uid, v_case.entity_id) THEN
    RAISE EXCEPTION 'This enforcement case belongs to a regulator outside your scope' USING ERRCODE = '42501';
  END IF;

  IF v_act = 'REQUEST' THEN
    IF NOT public.has_permission(v_uid, 'enforcement_management', 'workflow_action') THEN
      RAISE EXCEPTION 'You do not hold the authority required to request publication' USING ERRCODE = '42501';
    END IF;
    IF v_case.decision_at IS NULL OR v_case.withdrawn_at IS NOT NULL THEN
      RAISE EXCEPTION 'Only a decided enforcement case can be put forward for publication' USING ERRCODE = '22023';
    END IF;
    IF v_case.publication_state IN ('requested','published') THEN
      RAISE EXCEPTION 'Publication is already % for this case', v_case.publication_state USING ERRCODE = '22023';
    END IF;
    IF v_summary IS NULL OR length(v_summary) < 20 THEN
      RAISE EXCEPTION 'A public summary of at least 20 characters is required' USING ERRCODE = '22023';
    END IF;
    v_new := 'requested';
    PERFORM set_config('app.enforcement_publication', 'on', true);
    UPDATE enforcement_actions SET publication_state = v_new, public_summary = v_summary,
      publication_requested_by = v_uid, publication_requested_at = now(),
      publication_decided_by = NULL, publication_decided_at = NULL, publication_decision_note = NULL,
      updated_at = now()
     WHERE id = _case_id;

  ELSIF v_act IN ('AUTHORISE','REFUSE') THEN
    IF NOT public.has_permission(v_uid, 'enforcement_management', 'publish') THEN
      RAISE EXCEPTION 'You do not hold the publication authority required to authorise publication' USING ERRCODE = '42501';
    END IF;
    IF v_case.publication_state <> 'requested' THEN
      RAISE EXCEPTION 'There is no publication request awaiting authorisation on this case' USING ERRCODE = '22023';
    END IF;
    -- Independent authorisation, no Super Administrator exemption.
    IF v_uid IN (coalesce(v_case.publication_requested_by, '00000000-0000-0000-0000-000000000000'::uuid),
                 coalesce(v_case.referred_by, '00000000-0000-0000-0000-000000000000'::uuid),
                 coalesce(v_case.opened_by, '00000000-0000-0000-0000-000000000000'::uuid),
                 coalesce(v_case.decision_authority, '00000000-0000-0000-0000-000000000000'::uuid)) THEN
      RAISE EXCEPTION 'Independent authorisation: the officer who requested publication, referred the case or took the decision cannot authorise its publication'
        USING ERRCODE = '42501';
    END IF;
    IF v_act = 'REFUSE' AND (v_note IS NULL OR length(v_note) < 10) THEN
      RAISE EXCEPTION 'A reason of at least 10 characters is required to refuse publication' USING ERRCODE = '22023';
    END IF;
    v_new := CASE WHEN v_act = 'AUTHORISE' THEN 'published' ELSE 'refused' END;
    PERFORM set_config('app.enforcement_publication', 'on', true);
    UPDATE enforcement_actions SET publication_state = v_new,
      publication_decided_by = v_uid, publication_decided_at = now(), publication_decision_note = v_note,
      updated_at = now()
     WHERE id = _case_id;

  ELSIF v_act = 'WITHDRAW' THEN
    IF NOT public.has_permission(v_uid, 'enforcement_management', 'publish') THEN
      RAISE EXCEPTION 'You do not hold the publication authority required to withdraw publication' USING ERRCODE = '42501';
    END IF;
    IF v_case.publication_state <> 'published' THEN
      RAISE EXCEPTION 'This case is not published' USING ERRCODE = '22023';
    END IF;
    IF v_note IS NULL OR length(v_note) < 10 THEN
      RAISE EXCEPTION 'A reason of at least 10 characters is required to withdraw publication' USING ERRCODE = '22023';
    END IF;
    v_new := 'withdrawn';
    PERFORM set_config('app.enforcement_publication', 'on', true);
    UPDATE enforcement_actions SET publication_state = v_new,
      publication_decided_by = v_uid, publication_decided_at = now(), publication_decision_note = v_note,
      updated_at = now()
     WHERE id = _case_id;
  ELSE
    RAISE EXCEPTION 'Unknown publication action %', _action USING ERRCODE = '22023';
  END IF;
  PERFORM set_config('app.enforcement_publication', 'off', true);

  INSERT INTO enforcement_case_events (case_id, event_type, actor_id, note, detail)
  VALUES (_case_id, 'PUBLICATION_' || v_act, v_uid, coalesce(v_note, v_summary),
          jsonb_build_object('from_state', v_case.publication_state, 'to_state', v_new));

  PERFORM public.log_compliance_audit_as_actor(
    v_uid, 'WORKFLOW_TRANSITION'::compliance_audit_action, 'enforcement_actions', _case_id::text,
    jsonb_build_object('publication_state', v_case.publication_state),
    jsonb_build_object('publication_state', v_new),
    coalesce(v_note, v_summary), NULL, NULL, NULL,
    jsonb_build_object('process', 'P11', 'action', 'PUBLICATION_' || v_act));

  RETURN jsonb_build_object('case_id', _case_id, 'publication_state', v_new);
END $fn$;
