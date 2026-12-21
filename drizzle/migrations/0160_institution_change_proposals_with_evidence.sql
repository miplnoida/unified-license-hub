
-- 0160: institutions propose an address or ownership change with a supporting document;
-- named owners become parties only on application; ownership conflicts are refused;
-- the review buttons' actions are accepted and Apply uses the one governed routine.

CREATE OR REPLACE FUNCTION public.entity_change_can_propose(_entity_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT auth.uid() IS NOT NULL AND (
    (public.sec_is_internal_user(auth.uid()) AND public.has_permission(auth.uid(), 'entity_structure', 'propose'))
    OR public.wb_membership_capability(_entity_id, 'submit_structural_form'));
$$;
REVOKE ALL ON FUNCTION public.entity_change_can_propose(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.entity_change_can_propose(uuid) TO authenticated, service_role;

CREATE TABLE public.entity_change_set_evidence (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  change_set_id uuid NOT NULL REFERENCES public.entity_change_sets(id) ON DELETE CASCADE,
  storage_path text NOT NULL,
  file_name text NOT NULL,
  uploaded_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (change_set_id, storage_path)
);
CREATE INDEX entity_change_set_evidence_change_set_idx ON public.entity_change_set_evidence (change_set_id);
GRANT SELECT ON public.entity_change_set_evidence TO authenticated;
GRANT ALL ON public.entity_change_set_evidence TO service_role;
ALTER TABLE public.entity_change_set_evidence ENABLE ROW LEVEL SECURITY;
CREATE POLICY "change set evidence readable" ON public.entity_change_set_evidence FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM public.entity_change_sets cs
                  WHERE cs.id = entity_change_set_evidence.change_set_id
                    AND public.entity_structure_can_view(cs.entity_id)));

CREATE POLICY "entity change evidence upload" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'entity-change-evidence'
              AND public.entity_change_can_propose(((storage.foldername(name))[1])::uuid));
CREATE POLICY "entity change evidence read" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'entity-change-evidence'
         AND public.entity_structure_can_view(((storage.foldername(name))[1])::uuid));

-- Entity facts follow the own-institution rule (owner decision 2026-12-21).
ALTER POLICY "entity facts readable" ON public.entity_facts
  USING ((public.sec_is_internal_user(auth.uid())
          AND (public.has_permission(auth.uid(), 'entity_structure', 'view')
               OR public.has_permission(auth.uid(), 'licensee_management', 'view')))
         OR public.wb_entity_member(entity_id));

-- Parties that currently own the given party, directly or through a chain.
CREATE OR REPLACE FUNCTION public.ownership_upstream_parties(_party_id uuid)
RETURNS SETOF uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  WITH RECURSIVE up(pid, depth) AS (
    SELECT e.owner_party_id, 1 FROM public.ownership_interests e
     WHERE e.owned_party_id = _party_id AND e.superseded_at IS NULL AND e.effective_to IS NULL
       AND e.approval_status = 'APPROVED' AND e.is_direct
    UNION
    SELECT e.owner_party_id, up.depth + 1 FROM up
      JOIN public.ownership_interests e ON e.owned_party_id = up.pid
     WHERE e.superseded_at IS NULL AND e.effective_to IS NULL
       AND e.approval_status = 'APPROVED' AND e.is_direct AND up.depth < 12
  ) SELECT DISTINCT pid FROM up;
$$;
REVOKE ALL ON FUNCTION public.ownership_upstream_parties(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.ownership_change_conflicts(
  _owned_party uuid, _owner_party uuid, _economic numeric, _voting numeric, _ownership_type uuid)
RETURNS text[] LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_out text[] := ARRAY[]::text[]; v_ec numeric; v_vt numeric; v_name text;
BEGIN
  SELECT display_name INTO v_name FROM public.parties WHERE id = _owned_party;
  SELECT COALESCE(sum(e.economic_interest_percentage),0), COALESCE(sum(e.voting_rights_percentage),0)
    INTO v_ec, v_vt
    FROM public.ownership_interests e
   WHERE e.owned_party_id = _owned_party AND e.superseded_at IS NULL AND e.effective_to IS NULL
     AND e.approval_status = 'APPROVED' AND e.is_direct
     -- the same owner's existing record of the same type is replaced, not added to
     AND NOT (_owner_party IS NOT NULL AND e.owner_party_id = _owner_party
              AND COALESCE(e.ownership_type_id::text,'') = COALESCE(_ownership_type::text, COALESCE(e.ownership_type_id::text,'')));
  IF v_ec + COALESCE(_economic,0) > 100 THEN
    v_out := v_out || format('total economic interest in %s would be %s%%, above 100%%',
                             COALESCE(v_name,'the owned party'), trim_scale(v_ec + COALESCE(_economic,0)));
  END IF;
  IF v_vt + COALESCE(_voting,0) > 100 THEN
    v_out := v_out || format('total voting rights in %s would be %s%%, above 100%%',
                             COALESCE(v_name,'the owned party'), trim_scale(v_vt + COALESCE(_voting,0)));
  END IF;
  IF _owner_party IS NOT NULL AND (_owner_party = _owned_party
       OR _owned_party IN (SELECT public.ownership_upstream_parties(_owner_party))) THEN
    v_out := v_out || format('%s already owns the proposed owner, so this would create circular ownership',
                             COALESCE(v_name,'the owned party'));
  END IF;
  RETURN v_out;
END $$;
REVOKE ALL ON FUNCTION public.ownership_change_conflicts(uuid, uuid, numeric, numeric, uuid) FROM PUBLIC, anon, authenticated;

-- Finds the party for a named owner; with _create it is created when no recorded owner in this
-- institution's ownership chain has the same kind and name.
CREATE OR REPLACE FUNCTION public.entity_change_resolve_owner_party(_entity_id uuid, _pv jsonb, _create boolean)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_name text := btrim(COALESCE(_pv->>'owner_name',''));
        v_kind text := upper(COALESCE(NULLIF(_pv->>'owner_kind',''),'PERSON'));
        v_seed uuid; v_party uuid;
BEGIN
  IF v_name = '' THEN RETURN NULL; END IF;
  IF v_kind NOT IN ('PERSON','ORGANIZATION') THEN
    RAISE EXCEPTION 'Owner type must be a person or an organisation' USING ERRCODE = '22023';
  END IF;
  SELECT party_id INTO v_seed FROM public.licensees WHERE id = _entity_id;
  SELECT p.id INTO v_party
    FROM public.parties p
   WHERE p.party_kind = v_kind AND lower(btrim(p.display_name)) = lower(v_name)
     AND p.id IN (SELECT e.owner_party_id FROM public.ownership_interests e
                   WHERE e.owned_party_id = v_seed
                      OR e.owned_party_id IN (SELECT public.ownership_upstream_parties(v_seed)))
   ORDER BY p.created_at LIMIT 1;
  IF v_party IS NOT NULL OR NOT _create THEN RETURN v_party; END IF;

  INSERT INTO public.parties (party_kind, display_name) VALUES (v_kind, v_name) RETURNING id INTO v_party;
  IF v_kind = 'PERSON' THEN
    INSERT INTO public.persons (party_id, full_name) VALUES (v_party, v_name) ON CONFLICT (party_id) DO NOTHING;
  ELSE
    INSERT INTO public.organizations (party_id, legal_name, display_name) VALUES (v_party, v_name, v_name)
    ON CONFLICT (party_id) DO NOTHING;
  END IF;
  RETURN v_party;
END $$;
REVOKE ALL ON FUNCTION public.entity_change_resolve_owner_party(uuid, jsonb, boolean) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.entity_change_propose(
  _entity_id uuid, _change_kind text, _details jsonb, _summary text, _evidence jsonb,
  _effective_date date DEFAULT NULL, _regulatory_request_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE
  v_party uuid; v_item jsonb; v_cs jsonb; v_id uuid; v_num text; v_ev jsonb; v_path text;
  v_concept uuid; v_cur text; v_addr text; v_name text; v_kind text; v_owned uuid;
  v_ec text; v_vt text; v_type uuid; v_d jsonb := COALESCE(_details, '{}'::jsonb);
BEGIN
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
END $$;
REVOKE ALL ON FUNCTION public.entity_change_propose(uuid, text, jsonb, text, jsonb, date, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.entity_change_propose(uuid, text, jsonb, text, jsonb, date, uuid) TO authenticated, service_role;

-- What a reviewer sees with a change set: its documents and any ownership conflict.
CREATE OR REPLACE FUNCTION public.entity_change_set_review_info(_change_set_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_cs record; v_seed uuid; v_conf text[] := ARRAY[]::text[]; v_it record; v_pv jsonb; v_owner uuid;
BEGIN
  SELECT * INTO v_cs FROM public.entity_change_sets WHERE id = _change_set_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Change set not found'; END IF;
  IF NOT public.entity_structure_can_view(v_cs.entity_id) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  SELECT party_id INTO v_seed FROM public.licensees WHERE id = v_cs.entity_id;
  IF v_cs.status NOT IN ('APPLIED','REJECTED','WITHDRAWN','SUPERSEDED','CANCELLED') THEN
    FOR v_it IN SELECT * FROM public.entity_change_items
                 WHERE change_set_id = _change_set_id AND change_type = 'OWNERSHIP' AND operation <> 'CLOSE'
                 ORDER BY sequence LOOP
      v_pv := COALESCE(v_it.proposed_value, '{}'::jsonb);
      v_owner := COALESCE(NULLIF(v_pv->>'owner_party_id','')::uuid,
                          public.entity_change_resolve_owner_party(v_cs.entity_id, v_pv, false));
      v_conf := v_conf || public.ownership_change_conflicts(
        COALESCE(NULLIF(v_pv->>'owned_party_id','')::uuid, v_seed), v_owner,
        CASE WHEN v_pv->>'economic_interest_percentage' ~ '^[0-9]+(\.[0-9]+)?$' THEN (v_pv->>'economic_interest_percentage')::numeric END,
        CASE WHEN v_pv->>'voting_rights_percentage' ~ '^[0-9]+(\.[0-9]+)?$' THEN (v_pv->>'voting_rights_percentage')::numeric END,
        NULLIF(v_pv->>'ownership_type_id','')::uuid);
    END LOOP;
  END IF;
  RETURN jsonb_build_object(
    'conflicts', to_jsonb(v_conf),
    'evidence', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', e.id, 'path', e.storage_path,
                                   'file_name', e.file_name, 'created_at', e.created_at) ORDER BY e.created_at)
                            FROM public.entity_change_set_evidence e WHERE e.change_set_id = _change_set_id), '[]'::jsonb));
END $$;
REVOKE ALL ON FUNCTION public.entity_change_set_review_info(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.entity_change_set_review_info(uuid) TO authenticated, service_role;

-- Current registered address for the structure screen (same view check as the overview).
CREATE OR REPLACE FUNCTION public.entity_structure_registered_address(_entity_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_out jsonb;
BEGIN
  IF auth.uid() IS NULL OR NOT public.entity_structure_can_view(_entity_id) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;
  SELECT jsonb_build_object('address', f.value_text, 'valid_from', f.valid_from,
           'source_change_set', (SELECT cs.change_set_number FROM public.entity_change_sets cs WHERE cs.id = f.source_change_set_id),
           'history', (SELECT count(*) FROM public.entity_facts h
                        WHERE h.entity_id = _entity_id AND h.data_concept_id = f.data_concept_id AND h.valid_to IS NOT NULL))
    INTO v_out
    FROM public.entity_facts f JOIN public.data_concepts d ON d.id = f.data_concept_id
   WHERE f.entity_id = _entity_id AND d.code = 'ENTITY.REGISTERED_ADDRESS' AND f.valid_to IS NULL
   ORDER BY f.valid_from DESC LIMIT 1;
  RETURN COALESCE(v_out, jsonb_build_object('address', NULL));
END $$;
REVOKE ALL ON FUNCTION public.entity_structure_registered_address(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.entity_structure_registered_address(uuid) TO authenticated, service_role;

-- Review actions: accepted in any letter case, refused in the wrong state, and Apply goes
-- through apply_entity_change_set (the routine that writes every change type).
CREATE OR REPLACE FUNCTION public.entity_change_set_transition(_change_set_id uuid, _action text, _notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_cs record;
  v_uid uuid := auth.uid();
  v_action text := lower(btrim(COALESCE(_action,'')));
BEGIN
  SELECT * INTO v_cs FROM public.entity_change_sets WHERE id = _change_set_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Change set not found'; END IF;

  IF v_action = 'submit' THEN
    PERFORM public.wb_require('entity_structure','propose', v_cs.entity_id, 'submit_structural_form');
    IF v_cs.status <> 'DRAFT' THEN RAISE EXCEPTION 'Only draft change sets can be submitted'; END IF;
    UPDATE public.entity_change_sets SET status='SUBMITTED', submitted_by=v_uid, submitted_at=now(),
      updated_at=now() WHERE id=_change_set_id;

  ELSIF v_action = 'review' THEN
    PERFORM public.wb_require('entity_structure','review');
    IF v_cs.status NOT IN ('SUBMITTED','UNDER_REVIEW') THEN
      RAISE EXCEPTION 'Change set cannot be reviewed from status %', v_cs.status;
    END IF;
    UPDATE public.entity_change_sets SET status='RECOMMENDED', reviewed_by=v_uid, reviewed_at=now(),
      review_notes=_notes, updated_at=now() WHERE id=_change_set_id;

  ELSIF v_action = 'withdraw' THEN
    PERFORM public.wb_require('entity_structure','propose', v_cs.entity_id, 'submit_structural_form');
    IF v_cs.status IN ('APPLIED','REJECTED','WITHDRAWN') THEN
      RAISE EXCEPTION 'Change set cannot be withdrawn from status %', v_cs.status;
    END IF;
    UPDATE public.entity_change_sets SET status='WITHDRAWN', review_notes=COALESCE(_notes, review_notes),
      updated_at=now() WHERE id=_change_set_id;
    PERFORM public.create_audit_log(v_uid,'entity.change_set.withdrawn','entity_change_set',
      _change_set_id::text,NULL,jsonb_build_object('entity_id',v_cs.entity_id),NULL);

  ELSIF v_action = 'approve' THEN
    PERFORM public.wb_require('entity_structure','approve');
    IF v_cs.status NOT IN ('SUBMITTED','UNDER_REVIEW','RECOMMENDED') THEN
      RAISE EXCEPTION 'Change set cannot be approved from status %', v_cs.status;
    END IF;
    -- Maker-checker: proposer may never approve their own structural change
    IF v_uid IS NOT NULL AND v_cs.application_id IS NULL AND v_cs.regulatory_request_id IS NULL
       AND (v_uid = v_cs.submitted_by OR v_uid = v_cs.created_by) THEN
      RAISE EXCEPTION 'Maker-checker violation: the proposer of a structural change cannot approve it'
        USING ERRCODE = '42501';
    END IF;
    UPDATE public.entity_change_sets SET status='APPROVED', approved_by=v_uid, approved_at=now(),
      review_notes=COALESCE(_notes, review_notes), updated_at=now() WHERE id=_change_set_id;
    PERFORM public.create_audit_log(v_uid,'entity.change_set.approved','entity_change_set',
      _change_set_id::text,NULL,jsonb_build_object('entity_id',v_cs.entity_id),NULL);

  ELSIF v_action = 'reject' THEN
    PERFORM public.wb_require('entity_structure','approve');
    IF v_cs.status NOT IN ('SUBMITTED','UNDER_REVIEW','RECOMMENDED','APPROVED') THEN
      RAISE EXCEPTION 'Change set cannot be rejected from status %', v_cs.status;
    END IF;
    IF v_uid IS NOT NULL AND v_cs.application_id IS NULL AND v_cs.regulatory_request_id IS NULL
       AND (v_uid = v_cs.submitted_by OR v_uid = v_cs.created_by) THEN
      RAISE EXCEPTION 'Maker-checker violation: the proposer of a structural change cannot decide it'
        USING ERRCODE = '42501';
    END IF;
    UPDATE public.entity_change_sets SET status='REJECTED', rejected_by=v_uid, rejected_at=now(),
      rejection_reason=_notes, updated_at=now() WHERE id=_change_set_id;
    PERFORM public.create_audit_log(v_uid,'entity.change_set.rejected','entity_change_set',
      _change_set_id::text,NULL,jsonb_build_object('reason',_notes),NULL);

  ELSIF v_action = 'apply' THEN
    PERFORM public.wb_require('entity_structure','approve');
    RETURN public.apply_entity_change_set(_change_set_id) || jsonb_build_object('action','apply');
  ELSE
    RAISE EXCEPTION 'Unknown action %', _action;
  END IF;

  RETURN jsonb_build_object('success',true,'change_set_id',_change_set_id,'action',v_action);
END $function$;

CREATE OR REPLACE FUNCTION public.apply_entity_change_set(_change_set_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_cs record; v_ent record; v_it record; v_applied int := 0; v_skipped int := 0;
  v_eff timestamptz; v_pv jsonb; v_new_id uuid; v_rt uuid; v_party uuid;
  v_conf text[];
BEGIN
  PERFORM public.wb_require('entity_structure','apply');

  SELECT * INTO v_cs FROM public.entity_change_sets WHERE id = _change_set_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Change set not found'; END IF;
  IF v_cs.status = 'APPLIED' THEN
    RETURN jsonb_build_object('success',true,'idempotent',true,'change_set_id',_change_set_id);
  END IF;
  IF v_cs.status <> 'APPROVED' THEN
    RAISE EXCEPTION 'Only approved change sets can be applied (status %)', v_cs.status;
  END IF;

  -- lock canonical entity + concurrency check
  SELECT * INTO v_ent FROM public.licensees WHERE id = v_cs.entity_id FOR UPDATE;
  IF v_ent.structure_version <> v_cs.baseline_version THEN
    RAISE EXCEPTION 'Stale change set: entity structure changed since proposal (baseline %, current %)',
      v_cs.baseline_version, v_ent.structure_version;
  END IF;

  v_eff := COALESCE(v_cs.effective_date::timestamptz, now());

  FOR v_it IN SELECT * FROM public.entity_change_items WHERE change_set_id = _change_set_id ORDER BY sequence LOOP
    v_pv := COALESCE(v_it.proposed_value,'{}'::jsonb);
    v_new_id := NULL;
    BEGIN
      IF v_it.change_type = 'ENTITY_FACT' OR v_it.change_type = 'CLASSIFICATION' THEN
        UPDATE public.entity_facts
           SET valid_to = COALESCE(v_it.effective_from, v_eff), superseded_at = now(),
               approval_status = 'SUPERSEDED'
         WHERE entity_id = v_cs.entity_id AND data_concept_id = v_it.data_concept_id
           AND valid_to IS NULL;
        INSERT INTO public.entity_facts (entity_id, data_concept_id, value_text, value_number, value_date,
          value_boolean, value_uuid, value_json, valid_from, source_submission_id, source_form_version_id,
          source_change_set_id, verified_by, verified_at, approval_status)
        VALUES (v_cs.entity_id, v_it.data_concept_id, v_pv->>'value_text',
          NULLIF(v_pv->>'value_number','')::numeric, NULLIF(v_pv->>'value_date','')::date,
          NULLIF(v_pv->>'value_boolean','')::boolean, NULLIF(v_pv->>'value_uuid','')::uuid, v_pv->'value_json',
          COALESCE(v_it.effective_from, v_eff), v_cs.source_submission_id, v_cs.source_form_version_id,
          _change_set_id, auth.uid(), now(), 'APPROVED')
        RETURNING id INTO v_new_id;

      ELSIF v_it.change_type = 'ORGANIZATION_NAME' THEN
        UPDATE public.organization_names
           SET effective_to = COALESCE(v_it.effective_from, v_eff), is_current = false,
               name_type = CASE WHEN name_type = 'LEGAL' THEN 'FORMER_LEGAL' ELSE name_type END
         WHERE party_id = v_ent.party_id AND is_current
           AND name_type = COALESCE(v_pv->>'name_type','LEGAL');
        INSERT INTO public.organization_names (party_id, name_type, name, effective_from, is_current,
          source_submission_id, source_change_set_id)
        VALUES (v_ent.party_id, COALESCE(v_pv->>'name_type','LEGAL'), v_pv->>'name',
          COALESCE(v_it.effective_from, v_eff), true, v_cs.source_submission_id, _change_set_id)
        RETURNING id INTO v_new_id;
        IF COALESCE(v_pv->>'name_type','LEGAL') = 'LEGAL' THEN
          UPDATE public.organizations SET legal_name = v_pv->>'name', updated_at = now()
           WHERE party_id = v_ent.party_id;
          UPDATE public.licensees SET name = v_pv->>'name', updated_at = now() WHERE id = v_cs.entity_id;
          PERFORM public.create_audit_log(auth.uid(),'entity.name.changed','licensee',v_cs.entity_id::text,
            jsonb_build_object('name', v_ent.name), jsonb_build_object('name', v_pv->>'name'), NULL);
        END IF;

      ELSIF v_it.change_type = 'OWNERSHIP' THEN
        IF v_it.operation = 'CLOSE' THEN
          UPDATE public.ownership_interests
             SET effective_to = COALESCE(v_it.effective_from, v_eff), superseded_at = now(),
                 approval_status = 'SUPERSEDED', source_change_set_id = _change_set_id
           WHERE id = v_it.target_record_id AND effective_to IS NULL
          RETURNING id INTO v_new_id;
        ELSE
          v_party := NULLIF(v_pv->>'owner_party_id','')::uuid;
          IF v_party IS NULL AND COALESCE(btrim(v_pv->>'owner_name'),'') <> '' THEN
            -- A named owner becomes a party only now, at application of the approved change.
            v_party := public.entity_change_resolve_owner_party(v_cs.entity_id, v_pv, true);
            v_pv := v_pv || jsonb_build_object('owner_party_id', v_party);
            UPDATE public.entity_change_items SET proposed_value = v_pv WHERE id = v_it.id;
          END IF;
          IF v_party IS NULL THEN RAISE EXCEPTION 'owner_party_id required for ownership change'; END IF;
          v_conf := public.ownership_change_conflicts(
            COALESCE(NULLIF(v_pv->>'owned_party_id','')::uuid, v_ent.party_id), v_party,
            NULLIF(v_pv->>'economic_interest_percentage','')::numeric,
            NULLIF(v_pv->>'voting_rights_percentage','')::numeric,
            NULLIF(v_pv->>'ownership_type_id','')::uuid);
          IF COALESCE(array_length(v_conf,1),0) > 0 THEN
            RAISE EXCEPTION 'Ownership conflict: %', array_to_string(v_conf, '; ') USING ERRCODE = '22023';
          END IF;
          UPDATE public.ownership_interests
             SET effective_to = COALESCE(v_it.effective_from, v_eff), superseded_at = now(),
                 approval_status = 'SUPERSEDED'
           WHERE owned_party_id = COALESCE(NULLIF(v_pv->>'owned_party_id','')::uuid, v_ent.party_id)
             AND owner_party_id = v_party
             AND effective_to IS NULL
             AND COALESCE(ownership_type_id::text,'') = COALESCE(NULLIF(v_pv->>'ownership_type_id','')::text,COALESCE(ownership_type_id::text,''))
             AND COALESCE(share_class_id::text,'') = COALESCE(NULLIF(v_pv->>'share_class_id','')::text,COALESCE(share_class_id::text,''));
          INSERT INTO public.ownership_interests (owner_party_id, owned_party_id, ownership_type_id,
            share_class_id, shares_held, total_shares, economic_interest_percentage, voting_rights_percentage,
            beneficial_interest_percentage, is_direct, is_controller, is_ubo, control_determination,
            effective_from, approval_status, approved_by, approved_at, source_submission_id,
            source_form_version_id, source_change_set_id)
          VALUES (v_party,
            COALESCE(NULLIF(v_pv->>'owned_party_id','')::uuid, v_ent.party_id),
            NULLIF(v_pv->>'ownership_type_id','')::uuid,
            NULLIF(v_pv->>'share_class_id','')::uuid, NULLIF(v_pv->>'shares_held','')::numeric,
            NULLIF(v_pv->>'total_shares','')::numeric, NULLIF(v_pv->>'economic_interest_percentage','')::numeric,
            NULLIF(v_pv->>'voting_rights_percentage','')::numeric,
            NULLIF(v_pv->>'beneficial_interest_percentage','')::numeric,
            COALESCE((v_pv->>'is_direct')::boolean,true), COALESCE((v_pv->>'is_controller')::boolean,false),
            COALESCE((v_pv->>'is_ubo')::boolean,false),
            CASE WHEN COALESCE((v_pv->>'is_controller')::boolean,false) OR COALESCE((v_pv->>'is_ubo')::boolean,false)
                 THEN 'VERIFIED' ELSE 'NOT_ASSESSED' END,
            COALESCE(v_it.effective_from, v_eff), 'APPROVED', auth.uid(), now(), v_cs.source_submission_id,
            v_cs.source_form_version_id, _change_set_id)
          RETURNING id INTO v_new_id;
        END IF;
        PERFORM public.create_audit_log(auth.uid(),'entity.ownership.changed','licensee',v_cs.entity_id::text,
          v_it.current_value, v_pv, jsonb_build_object('change_set_id',_change_set_id));

      ELSIF v_it.change_type = 'APPOINTMENT' THEN
        IF v_it.operation = 'CLOSE' THEN
          UPDATE public.entity_appointments
             SET effective_to = COALESCE(v_it.effective_from, v_eff), status='ENDED',
                 superseded_at = now(), source_change_set_id = _change_set_id
           WHERE id = v_it.target_record_id AND effective_to IS NULL
          RETURNING id INTO v_new_id;
        ELSE
          v_party := NULLIF(v_pv->>'person_party_id','')::uuid;
          SELECT id INTO v_rt FROM public.role_types
           WHERE id = NULLIF(v_pv->>'role_type_id','')::uuid
              OR key = NULLIF(v_pv->>'role_type_key','') LIMIT 1;
          IF v_party IS NULL OR v_rt IS NULL THEN
            RAISE EXCEPTION 'person_party_id and a configured role type are required for an appointment';
          END IF;
          INSERT INTO public.entity_appointments (entity_id, person_party_id, role_type_id, appointment_date,
            effective_from, is_executive, status, regulatory_approval_status, fp_individual_id,
            source_submission_id, source_form_version_id, source_change_set_id)
          VALUES (v_cs.entity_id, v_party, v_rt, NULLIF(v_pv->>'appointment_date','')::date,
            COALESCE(v_it.effective_from, v_eff), NULLIF(v_pv->>'is_executive','')::boolean, 'ACTIVE',
            CASE WHEN (SELECT requires_fit_and_proper FROM public.role_types WHERE id = v_rt)
                 THEN 'PENDING' ELSE 'NOT_REQUIRED' END,
            NULLIF(v_pv->>'fp_individual_id','')::uuid, v_cs.source_submission_id,
            v_cs.source_form_version_id, _change_set_id)
          RETURNING id INTO v_new_id;
        END IF;
        PERFORM public.create_audit_log(auth.uid(),'entity.appointment.changed','licensee',v_cs.entity_id::text,
          v_it.current_value, v_pv, jsonb_build_object('change_set_id',_change_set_id));

      ELSIF v_it.change_type = 'RELATIONSHIP' THEN
        IF v_it.operation = 'CLOSE' THEN
          UPDATE public.party_relationships
             SET effective_to = COALESCE(v_it.effective_from, v_eff), status='ENDED',
                 superseded_at = now(), source_change_set_id = _change_set_id
           WHERE id = v_it.target_record_id AND effective_to IS NULL
          RETURNING id INTO v_new_id;
        ELSE
          SELECT id INTO v_rt FROM public.relationship_types
           WHERE id = NULLIF(v_pv->>'relationship_type_id','')::uuid
              OR key = NULLIF(v_pv->>'relationship_type_key','') LIMIT 1;
          IF v_rt IS NULL THEN RAISE EXCEPTION 'A configured relationship type is required'; END IF;
          INSERT INTO public.party_relationships (source_party_id, target_party_id, relationship_type_id,
            entity_id, effective_from, status, notes, source_submission_id, source_form_version_id,
            source_change_set_id)
          VALUES (COALESCE(NULLIF(v_pv->>'source_party_id','')::uuid, v_ent.party_id),
            NULLIF(v_pv->>'target_party_id','')::uuid, v_rt, v_cs.entity_id,
            COALESCE(v_it.effective_from, v_eff), 'ACTIVE', v_pv->>'notes',
            v_cs.source_submission_id, v_cs.source_form_version_id, _change_set_id)
          RETURNING id INTO v_new_id;
        END IF;
        PERFORM public.create_audit_log(auth.uid(),'entity.relationship.changed','licensee',v_cs.entity_id::text,
          v_it.current_value, v_pv, jsonb_build_object('change_set_id',_change_set_id));
      ELSE
        RAISE EXCEPTION 'Unsupported change type %', v_it.change_type;
      END IF;

      UPDATE public.entity_change_items SET apply_status='APPLIED', applied_record_id=v_new_id
       WHERE id = v_it.id;
      v_applied := v_applied + 1;
    EXCEPTION WHEN others THEN
      UPDATE public.entity_change_items SET apply_status='FAILED', apply_error=SQLERRM WHERE id = v_it.id;
      RAISE;
    END;
  END LOOP;

  UPDATE public.licensees SET structure_version = structure_version + 1, updated_at = now()
   WHERE id = v_cs.entity_id;
  UPDATE public.entity_change_sets SET status='APPLIED', applied_by=auth.uid(), applied_at=now(),
    updated_at=now() WHERE id = _change_set_id;

  PERFORM public.create_audit_log(auth.uid(),'entity.change_set.applied','entity_change_set',
    _change_set_id::text, NULL,
    jsonb_build_object('entity_id',v_cs.entity_id,'applied',v_applied,'skipped',v_skipped), NULL);

  RETURN jsonb_build_object('success',true,'change_set_id',_change_set_id,'applied',v_applied);
END $function$;
