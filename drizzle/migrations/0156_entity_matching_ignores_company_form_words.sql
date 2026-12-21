-- Name comparison key: letters and digits only, with company-form words (Limited/Ltd, Inc, Corp,
-- Company/Co, PLC, LLC, LLP, The) left out, so "X Limited" and "X Ltd" are seen as the same name.
-- Falls back to the plain key when nothing else is left.
CREATE OR REPLACE FUNCTION public.entity_name_match_key(_name text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path TO 'public'
AS $fn$
  SELECT COALESCE(
    NULLIF(regexp_replace(
      regexp_replace(
        ' ' || regexp_replace(upper(COALESCE(_name, '')), '[^A-Z0-9]+', ' ', 'g') || ' ',
        ' (LIMITED|LTD|INCORPORATED|INC|CORPORATION|CORP|COMPANY|CO|PLC|LLC|LLP|THE)(?= )', '', 'g'),
      '[^A-Z0-9]', '', 'g'), ''),
    regexp_replace(upper(COALESCE(_name, '')), '[^A-Z0-9]', '', 'g'));
$fn$;

CREATE OR REPLACE FUNCTION public.entity_resolve_identity(_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_name text := btrim(COALESCE(_payload->>'legal_name',''));
  v_name_norm text := public.entity_name_match_key(_payload->>'legal_name');
  v_ids jsonb := COALESCE(_payload->'identifiers', '[]'::jsonb);
  v_licence text := upper(regexp_replace(COALESCE(_payload->>'license_number',''), '[^A-Za-z0-9]', '', 'g'));
  v_app uuid := NULLIF(_payload->>'application_id','')::uuid;
  rec jsonb;
  v_type uuid;
  v_norm text;
  v_entity uuid;
  v_case uuid;
  v_case_no text;
  v_policy uuid;
  v_outcome text := 'NO_MATCH';
  cand RECORD;
  v_candidates jsonb := '[]'::jsonb;
  v_exact_basis text;
BEGIN
  IF uid IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
  IF v_name = '' THEN RAISE EXCEPTION 'legal_name is required' USING ERRCODE='22023'; END IF;

  SELECT id INTO v_policy FROM public.entity_resolution_policies WHERE is_default AND is_active LIMIT 1;

  -- 1. Authoritative identifier match (canonical normalization service)
  FOR rec IN SELECT jsonb_array_elements(v_ids) LOOP
    SELECT id INTO v_type FROM public.entity_identifier_types
      WHERE key = rec->>'type' AND is_active;
    CONTINUE WHEN v_type IS NULL;
    v_norm := public.normalize_entity_identifier(v_type, rec->>'value');
    CONTINUE WHEN COALESCE(v_norm,'') = '';
    SELECT ei.entity_id INTO v_entity
      FROM public.entity_identifiers ei
     WHERE ei.identifier_type_id = v_type AND ei.normalized_value = v_norm
       AND (ei.effective_to IS NULL OR ei.effective_to > now())
     LIMIT 1;
    IF v_entity IS NOT NULL THEN
      v_outcome := 'EXACT_MATCH';
      v_exact_basis := 'identifier:' || (rec->>'type');
      EXIT;
    END IF;
  END LOOP;

  -- 2. Licence number is only a LOOKUP SIGNAL, resolved through entity_licenses
  IF v_entity IS NULL AND v_licence <> '' THEN
    SELECT el.entity_id INTO v_entity
      FROM public.entity_licenses el
      JOIN public.licenses lic ON lic.id = el.license_id
     WHERE upper(regexp_replace(lic.license_number, '[^A-Za-z0-9]', '', 'g')) = v_licence
     LIMIT 1;
    IF v_entity IS NOT NULL THEN
      v_outcome := 'EXACT_MATCH';
      v_exact_basis := 'licence_lookup';
    END IF;
  END IF;

  IF v_entity IS NOT NULL THEN
    -- Follow merge lineage to the survivor entity
    WHILE (SELECT merged_into_entity_id FROM public.licensees WHERE id = v_entity) IS NOT NULL LOOP
      SELECT merged_into_entity_id INTO v_entity FROM public.licensees WHERE id = v_entity;
    END LOOP;
    RETURN jsonb_build_object(
      'outcome', 'EXACT_MATCH', 'entity_id', v_entity, 'match_basis', v_exact_basis,
      'entity', public.entity_registry_entity_dto(v_entity), 'case_id', NULL,
      'candidates', '[]'::jsonb);
  END IF;

  -- 3. Candidate signals (names are never deterministic identity)
  v_case_no := 'ERC-' || to_char(now(), 'YYYYMMDD') || '-' ||
               lpad(((extract(epoch from clock_timestamp())::bigint) % 100000)::text, 5, '0');

  FOR cand IN
    SELECT l.id,
           CASE
             WHEN public.entity_name_match_key(COALESCE(o.legal_name, l.name)) = v_name_norm THEN 80
             WHEN public.entity_name_match_key(COALESCE(o.legal_name, l.name)) LIKE '%'||v_name_norm||'%'
               OR v_name_norm LIKE '%'||public.entity_name_match_key(COALESCE(o.legal_name, l.name))||'%' THEN 55
             ELSE 0
           END AS score,
           COALESCE(o.legal_name, l.name) AS legal_name
    FROM public.licensees l
    LEFT JOIN public.organizations o ON o.party_id = l.party_id
    WHERE l.merged_into_entity_id IS NULL AND v_name_norm <> ''
      AND public.entity_name_match_key(COALESCE(o.legal_name, l.name)) <> ''
    ORDER BY 2 DESC
    LIMIT 10
  LOOP
    CONTINUE WHEN cand.score = 0;
    IF v_case IS NULL THEN
      INSERT INTO public.entity_resolution_cases
        (case_number, status, outcome, subject_name, subject_identifiers, subject_payload,
         resolution_policy_id, application_id, requested_by)
      VALUES (v_case_no, 'OPEN', 'POSSIBLE_MATCH', v_name, v_ids, _payload, v_policy, v_app, uid)
      RETURNING id INTO v_case;
      v_outcome := 'POSSIBLE_MATCH';
    END IF;
    INSERT INTO public.entity_match_candidates (case_id, entity_id, match_score, match_basis, signals)
    VALUES (v_case, cand.id, cand.score, 'name_similarity',
            jsonb_build_object('candidate_legal_name', cand.legal_name, 'subject_legal_name', v_name));
    v_candidates := v_candidates || jsonb_build_array(jsonb_build_object(
      'entity_id', cand.id, 'legal_name', cand.legal_name,
      'match_score', cand.score, 'match_basis', 'name_similarity'));
  END LOOP;

  IF v_case IS NOT NULL THEN
    INSERT INTO public.entity_resolution_events (case_id, event_type, actor_id, detail)
    VALUES (v_case, 'entity.resolution.requested', uid, jsonb_build_object('outcome','POSSIBLE_MATCH'));
    PERFORM public.create_audit_log(uid, 'entity.resolution.requested', 'entity_resolution_case', v_case::text,
      NULL, jsonb_build_object('subject_name', v_name, 'outcome','POSSIBLE_MATCH'), '{}'::jsonb);
  END IF;

  RETURN jsonb_build_object(
    'outcome', v_outcome, 'entity_id', NULL, 'case_id', v_case,
    'case_number', CASE WHEN v_case IS NULL THEN NULL ELSE v_case_no END,
    'candidates', v_candidates);
END $function$;
