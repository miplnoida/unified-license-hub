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

CREATE OR REPLACE FUNCTION public.entity_structure_overview(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_out jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '42501'; END IF;
  IF NOT public.entity_structure_can_view(_entity_id) THEN
    RAISE EXCEPTION 'Not permitted' USING ERRCODE = '42501';
  END IF;

  SELECT jsonb_build_object(
    'entity_id', l.id,
    'name', l.name,
    'party_id', l.party_id,
    'sector_id', l.sector_id,
    'sub_sector_id', l.sub_sector_id,
    'category_id', l.category_id,
    'status', l.status,
    'lifecycle_stage_id', l.lifecycle_stage_id,
    'identity_status_id', l.identity_status_id,
    'merged_into_entity_id', l.merged_into_entity_id,
    'structure_version', l.structure_version,
    'publication_policy_id', l.publication_policy_id,
    'publication_policy', (SELECT p.key FROM public.registry_publication_policies p WHERE p.id = l.publication_policy_id),
    'publication_policy_label', (SELECT p.label FROM public.registry_publication_policies p WHERE p.id = l.publication_policy_id),
    'licences', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('license_id', el.license_id, 'is_primary', el.is_primary,
                                          'effective_from', el.effective_from, 'effective_to', el.effective_to)
             ORDER BY el.effective_from DESC)
      FROM public.entity_licenses el WHERE el.entity_id = l.id), '[]'::jsonb),
    'ownership_count', (SELECT count(*) FROM public.ownership_interests o WHERE o.owned_entity_id = l.id AND o.effective_to IS NULL),
    'controller_count', (SELECT count(*) FROM public.ownership_interests o WHERE o.owned_entity_id = l.id AND o.effective_to IS NULL AND o.is_controller),
    'ubo_count', (SELECT count(*) FROM public.ownership_interests o WHERE o.owned_entity_id = l.id AND o.effective_to IS NULL AND o.is_ubo),
    'relationship_count', (SELECT count(*) FROM public.party_relationships r WHERE r.entity_id = l.id AND r.effective_to IS NULL),
    'board_count', (SELECT count(*) FROM public.entity_appointments a JOIN public.role_types rt ON rt.id = a.role_type_id
                     WHERE a.entity_id = l.id AND a.effective_to IS NULL AND rt.is_governance),
    'key_function_count', (SELECT count(*) FROM public.entity_appointments a JOIN public.role_types rt ON rt.id = a.role_type_id
                     WHERE a.entity_id = l.id AND a.effective_to IS NULL AND NOT rt.is_governance),
    'open_requests', (SELECT count(*) FROM public.regulatory_requests r WHERE r.entity_id = l.id AND r.status NOT IN ('CLOSED','REJECTED','WITHDRAWN')),
    'pending_change_sets', (SELECT count(*) FROM public.entity_change_sets cs WHERE cs.entity_id = l.id AND cs.status NOT IN ('APPLIED','REJECTED','WITHDRAWN')),
    'names', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('name', n.name, 'name_type', n.name_type, 'is_current', n.is_current,
                                          'effective_from', n.effective_from, 'effective_to', n.effective_to)
             ORDER BY n.effective_from DESC)
      FROM public.organization_names n WHERE n.party_id = l.party_id), '[]'::jsonb)
  ) INTO v_out
  FROM public.licensees l
  WHERE l.id = _entity_id;

  IF v_out IS NULL THEN RAISE EXCEPTION 'Entity not found'; END IF;
  RETURN v_out;
END $function$;

CREATE OR REPLACE FUNCTION public.wb_require(_module text, _action text, _entity_id uuid DEFAULT NULL::uuid, _capability text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _entity_id IS NULL AND public.has_permission(auth.uid(), _module, _action) THEN RETURN; END IF;
  IF _entity_id IS NOT NULL
     AND public.sec_is_internal_user(auth.uid())
     AND public.has_permission(auth.uid(), _module, _action) THEN RETURN; END IF;
  IF _entity_id IS NOT NULL AND _capability IS NOT NULL
     AND public.wb_membership_capability(_entity_id, _capability) THEN RETURN; END IF;
  RAISE EXCEPTION 'Not authorized: %.%', _module, _action USING ERRCODE = '42501';
END $function$;

CREATE OR REPLACE FUNCTION public.regulatory_request_available_types(_entity_id uuid)
 RETURNS TABLE(key text, label text, description text, requires_change_set boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT t.key, t.label, t.description, t.requires_change_set
    FROM public.regulatory_request_types t
   WHERE t.is_active
     AND ((public.sec_is_internal_user(auth.uid())
           AND public.has_permission(auth.uid(),'regulatory_requests','create'))
          OR (t.external_startable
              AND public.wb_membership_capability(_entity_id, COALESCE(t.min_membership_capability,'start_regulatory_request'))))
   ORDER BY t.sort_order, t.label;
$function$;

CREATE OR REPLACE FUNCTION public.regulatory_request_start(_entity_id uuid, _request_type_key text, _effective_date date DEFAULT NULL::date, _summary text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_type record; v_req record; v_res jsonb; v_item jsonb; v_pinned int := 0; v_missing int := 0;
BEGIN
  SELECT * INTO v_type FROM public.regulatory_request_types
   WHERE key = _request_type_key AND is_active;
  IF NOT FOUND THEN RAISE EXCEPTION 'Unknown or inactive request type %', _request_type_key; END IF;

  PERFORM public.wb_require('regulatory_requests','create', _entity_id,
    COALESCE(v_type.min_membership_capability,'start_regulatory_request'));

  INSERT INTO public.regulatory_requests (entity_id, request_type_id, status, effective_date, summary, created_by)
  VALUES (_entity_id, v_type.id, 'DRAFT', _effective_date, _summary, auth.uid())
  RETURNING * INTO v_req;

  v_res := public.resolve_applicable_form_package(jsonb_build_object(
    'request_type_key', _request_type_key,
    'lifecycle_key', 'authorised',
    'regulator_id', public.entity_reporting_regulator(_entity_id)::text,
    'sector_id', (SELECT sector_id::text FROM public.licensees WHERE id = _entity_id),
    'sub_sector_id', (SELECT sub_sector_id::text FROM public.licensees WHERE id = _entity_id),
    'category_id', (SELECT category_id::text FROM public.licensees WHERE id = _entity_id)));

  IF (v_res->>'resolved')::boolean THEN
    UPDATE public.regulatory_requests SET package_id = (v_res->>'package_id')::uuid WHERE id = v_req.id;
    FOR v_item IN SELECT * FROM jsonb_array_elements(v_res->'items') LOOP
      IF NULLIF(v_item->>'form_version_id','') IS NULL THEN v_missing := v_missing + 1; CONTINUE; END IF;
      INSERT INTO public.regulatory_request_form_requirements
        (request_id, template_id, form_version_id, package_id, is_required, sequence)
      VALUES (v_req.id, (v_item->>'template_id')::uuid, (v_item->>'form_version_id')::uuid,
              (v_res->>'package_id')::uuid, COALESCE((v_item->>'is_required')::boolean,true),
              COALESCE((v_item->>'sequence')::int,0))
      ON CONFLICT (request_id, template_id) DO NOTHING;
      v_pinned := v_pinned + 1;
    END LOOP;
  END IF;

  PERFORM public.create_audit_log(auth.uid(),'regulatory_request.created','regulatory_request',
    v_req.id::text, NULL, jsonb_build_object('entity_id',_entity_id,'type',_request_type_key,
    'pinned_forms',v_pinned,'skipped_unpublished',v_missing), NULL);

  RETURN jsonb_build_object('success',true,'request_id',v_req.id,'request_number',v_req.request_number,
    'pinned_forms',v_pinned,'skipped_unpublished',v_missing,'package_resolved',(v_res->>'resolved')::boolean);
END $function$;

CREATE OR REPLACE FUNCTION public.entity_ownership_network(_entity_id uuid, _as_of date DEFAULT CURRENT_DATE, _max_depth integer DEFAULT 10, _max_nodes integer DEFAULT 300)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); v_reg uuid;
BEGIN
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

ALTER POLICY "regulatory requests readable" ON public.regulatory_requests
  USING ((public.sec_is_internal_user(auth.uid()) AND public.has_permission(auth.uid(), 'regulatory_requests'::text, 'view'::text)) OR public.wb_entity_member(entity_id));
ALTER POLICY "ownership readable" ON public.ownership_interests
  USING ((public.sec_is_internal_user(auth.uid()) AND public.has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)) OR public.wb_entity_member(owned_entity_id));
ALTER POLICY "appointments readable" ON public.entity_appointments
  USING ((public.sec_is_internal_user(auth.uid()) AND (public.has_permission(auth.uid(), 'entity_structure'::text, 'view'::text) OR public.has_permission(auth.uid(), 'fit_and_proper'::text, 'view'::text))) OR public.wb_entity_member(entity_id));
ALTER POLICY "party relationships readable" ON public.party_relationships
  USING ((public.sec_is_internal_user(auth.uid()) AND public.has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)) OR ((entity_id IS NOT NULL) AND public.wb_entity_member(entity_id)));
ALTER POLICY "change sets readable" ON public.entity_change_sets
  USING ((public.sec_is_internal_user(auth.uid()) AND public.has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)) OR public.wb_entity_member(entity_id));
ALTER POLICY "change items readable" ON public.entity_change_items
  USING (EXISTS (SELECT 1 FROM public.entity_change_sets cs WHERE cs.id = entity_change_items.change_set_id AND ((public.sec_is_internal_user(auth.uid()) AND public.has_permission(auth.uid(), 'entity_structure'::text, 'view'::text)) OR public.wb_entity_member(cs.entity_id))));