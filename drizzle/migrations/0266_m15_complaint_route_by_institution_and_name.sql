-- A complaint about an identified institution is received by that institution's regulator
-- (existing ownership: sub-sector's sector, then sector — entity_regulatory_scope). When no
-- institution is identified, or its regulator cannot be determined, the configured intake route stays.
CREATE OR REPLACE FUNCTION public.complaint_route_to_institution_regulator(_complaint_id uuid)
 RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp'
AS $fn$
DECLARE v_lic uuid; v_reg uuid; v_cur uuid;
BEGIN
  SELECT c.regulator_id,
         COALESCE((SELECT cr.licensee_id FROM public.complaint_respondents cr
                    WHERE cr.complaint_id = c.id AND cr.licensee_id IS NOT NULL
                    ORDER BY cr.is_primary DESC, cr.created_at ASC LIMIT 1), c.licensee_id)
    INTO v_cur, v_lic
    FROM public.complaints c WHERE c.id = _complaint_id;
  IF v_lic IS NULL THEN RETURN v_cur; END IF;
  v_reg := NULLIF(public.entity_regulatory_scope(v_lic)->>'regulator_id','')::uuid;
  IF v_reg IS NULL OR NOT EXISTS (SELECT 1 FROM public.regulators r WHERE r.id = v_reg) THEN
    RETURN v_cur;
  END IF;
  IF v_cur IS DISTINCT FROM v_reg THEN
    UPDATE public.complaints SET regulator_id = v_reg WHERE id = _complaint_id;
  END IF;
  RETURN v_reg;
END;
$fn$;
REVOKE ALL ON FUNCTION public.complaint_route_to_institution_regulator(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complaint_route_to_institution_regulator(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.create_complaint(_payload jsonb)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT public.create_complaint(
    COALESCE(
      NULLIF(_payload->>'variant',''),
      CASE WHEN COALESCE(_payload->>'intake_source','') IN ('internal','staff_intake')
           THEN 'internal' ELSE 'licensee' END
    ),
    _payload
  );
$function$;

CREATE OR REPLACE FUNCTION public.create_complaint(_variant text, _payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_variant text := lower(coalesce(_variant,'internal'));
  v_is_internal boolean;
  v_regulator uuid := NULLIF(_payload->>'regulator_id','')::uuid;
  v_licensee uuid := NULLIF(_payload->>'licensee_id','')::uuid;
  v_subject text := btrim(coalesce(_payload->>'subject',''));
  v_desc    text := btrim(coalesce(_payload->>'description',''));
  v_email   text := NULLIF(_payload->>'email','');
  v_type_id uuid := NULLIF(_payload->>'complaint_type_id','')::uuid;
  v_crc_id uuid := NULLIF(_payload->>'conduct_risk_category_id','')::uuid;
  v_product_id uuid := NULLIF(_payload->>'product_id','')::uuid;
  v_channel_id uuid := NULLIF(_payload->>'channel_id','')::uuid;
  v_customer_type text := NULLIF(_payload->>'customer_type','');
  v_sev text;
  v_prio text;
  v_intake text := NULLIF(_payload->>'intake_source','');
  v_anon boolean := coalesce((_payload->>'anonymous')::boolean, false);
  v_vuln boolean := coalesce((_payload->>'vulnerability_indicator')::boolean, false);
  v_vuln_notes text := NULLIF(_payload->>'vulnerability_notes','');
  v_vuln_cat text := NULLIF(_payload->>'vulnerability_category','');
  v_workflow_id uuid;
  v_workflow_version uuid;
  v_first_step uuid;
  v_first_step_key text;
  v_id uuid;
  v_wi_id uuid;
  v_errors jsonb := '[]'::jsonb;
  v_row jsonb;
  v_decision jsonb;
  v_structured jsonb := '{}'::jsonb;
BEGIN
  IF v_variant NOT IN ('public','licensee','internal','staff') THEN
    RAISE EXCEPTION 'Invalid variant: %', v_variant USING ERRCODE='22023';
  END IF;

  IF v_variant IN ('licensee','internal','staff') AND v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE='42501';
  END IF;

  v_decision := public.complaint_intake_decide(v_variant, v_regulator, _payload);
  v_sev    := v_decision->>'severity';
  v_prio   := v_decision->>'priority';
  v_errors := COALESCE(v_decision->'errors', '[]'::jsonb);
  IF NOT v_vuln THEN
    v_vuln_notes := NULL; v_vuln_cat := NULL;
  END IF;

  IF v_customer_type IS NOT NULL
     AND lower(v_customer_type) NOT IN ('retail','sme','corporate','vulnerable','other') THEN
    v_customer_type := NULL;
  ELSIF v_customer_type IS NOT NULL THEN
    v_customer_type := lower(v_customer_type);
  END IF;

  IF v_crc_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.conduct_risk_categories WHERE id = v_crc_id) THEN
    v_crc_id := NULL;
  END IF;
  IF v_product_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.conduct_products WHERE id = v_product_id) THEN
    v_product_id := NULL;
  END IF;
  IF v_channel_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.conduct_channels WHERE id = v_channel_id) THEN
    v_channel_id := NULL;
  END IF;
  -- A respondent that is not on the register must never be forced onto a licence id.
  IF v_licensee IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.licensees WHERE id = v_licensee) THEN
    v_licensee := NULL;
  END IF;

  IF jsonb_array_length(v_errors) > 0 THEN
    RAISE EXCEPTION 'validation_failed'
      USING ERRCODE = '22023', DETAIL = v_errors::text, HINT = 'complaint_validation';
  END IF;

  v_is_internal := (v_variant IN ('internal','staff'));
  IF v_intake IS NULL THEN
    v_intake := v_decision->>'intake_source';
  END IF;

  INSERT INTO public.complaints (
    complainant_id, subject, description, email, severity, priority, status,
    intake_source, internal_created_by, complaint_type_id, licensee_id, regulator_id,
    conduct_risk_category_id, product_id, channel_id, customer_type,
    vulnerability_indicator, vulnerability_notes, vulnerability_category
  ) VALUES (
    CASE WHEN v_variant IN ('public') AND v_anon THEN NULL
         WHEN v_is_internal THEN NULL
         ELSE v_uid END,
    v_subject, v_desc,
    COALESCE(v_email, CASE WHEN v_uid IS NOT NULL THEN (SELECT email FROM auth.users WHERE id=v_uid) END),
    v_sev, v_prio, 'submitted',
    v_intake,
    CASE WHEN v_is_internal THEN v_uid END,
    v_type_id, v_licensee, v_regulator,
    v_crc_id, v_product_id, v_channel_id, v_customer_type,
    v_vuln, v_vuln_notes, v_vuln_cat
  ) RETURNING id INTO v_id;

  -- Canonical structured records (parties, respondents, contact, support,
  -- details, jurisdiction scaffold, tracking credential) — same transaction.
  IF _payload ?| ARRAY['parties','respondents','contact_preference','support_declaration','intake_details']
     OR v_variant = 'public' THEN
    v_structured := public.complaint_intake_persist_structured(v_id, v_variant, _payload);
  END IF;

  -- Routing: a complaint about an identified institution is received by that institution's regulator.
  PERFORM public.complaint_route_to_institution_regulator(v_id);

  SELECT id INTO v_workflow_id FROM public.approval_workflows
    WHERE lower(name) LIKE '%complaint%' ORDER BY created_at LIMIT 1;

  IF v_workflow_id IS NOT NULL THEN
    SELECT id INTO v_workflow_version FROM public.approval_workflow_versions
      WHERE workflow_id = v_workflow_id AND status='published'
      ORDER BY version_number DESC LIMIT 1;

    SELECT id, step_key INTO v_first_step, v_first_step_key FROM public.approval_steps
      WHERE workflow_id = v_workflow_id
      ORDER BY step_order ASC NULLS LAST LIMIT 1;

    IF v_workflow_version IS NOT NULL THEN
      INSERT INTO public.workflow_instances (
        workflow_id, workflow_version_id, entity_type, entity_id,
        current_step_id, current_step_key, status
      ) VALUES (
        v_workflow_id, v_workflow_version, 'complaint', v_id,
        v_first_step, v_first_step_key, 'active'
      )
      ON CONFLICT (entity_id, entity_type) WHERE status = ANY (ARRAY['active','paused']) DO NOTHING
      RETURNING id INTO v_wi_id;
    END IF;
  END IF;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, metadata)
  VALUES (v_uid, 'complaint.created', 'complaint', v_id,
    jsonb_build_object('variant', v_variant, 'intake_source', v_intake,
                       'workflow_instance_id', v_wi_id,
                       'respondent_match_states', (
                         SELECT jsonb_agg(DISTINCT r.match_state)
                           FROM public.complaint_respondents r WHERE r.complaint_id = v_id)));

  BEGIN
    INSERT INTO public.notification_outbox (event_key, entity_type, entity_id, channel, payload)
    VALUES ('complaint.created','complaint',v_id,'in_app',
      jsonb_build_object('variant',v_variant,'complaint_id',v_id));
  EXCEPTION WHEN unique_violation THEN NULL;
  END;

  SELECT to_jsonb(c.*) INTO v_row FROM public.complaints c WHERE c.id = v_id;
  RETURN jsonb_build_object(
    'id', v_id,
    'complaint_number', v_row->>'complaint_number',
    'workflow_instance_id', v_wi_id,
    'tracking_access_code', v_structured->>'tracking_access_code',
    'complaint', v_row
  );
END;
$function$

;

-- Name of a complaint's own institution for staff who may already open that complaint
-- (complaint staff do not hold the institution-register view permission).
CREATE OR REPLACE FUNCTION public.complaint_linked_institution(_complaint_id uuid)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE c public.complaints;
BEGIN
  c := public.mc02_complaint_guard(_complaint_id, 'view');
  IF c.licensee_id IS NULL THEN RETURN NULL; END IF;
  RETURN (SELECT jsonb_build_object('id', l.id, 'name', l.name,
            'license_number', (SELECT li.license_number FROM public.licenses li WHERE li.id = l.license_id))
            FROM public.licensees l WHERE l.id = c.licensee_id);
END;
$fn$;
REVOKE ALL ON FUNCTION public.complaint_linked_institution(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complaint_linked_institution(uuid) TO authenticated, service_role;
