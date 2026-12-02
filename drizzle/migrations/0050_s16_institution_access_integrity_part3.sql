CREATE OR REPLACE FUNCTION public.entity_self_profile(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v jsonb;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  -- Only an approved, in-force member of this entity (or a super admin) may read it.
  IF NOT public.is_super_admin(auth.uid()) AND NOT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
     WHERE (m.user_id = auth.uid() AND m.entity_id = _entity_id AND m.status = 'APPROVED'
       AND (m.effective_to IS NULL OR m.effective_to > now())) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
  ) THEN
    RAISE EXCEPTION 'Not a member of this entity' USING ERRCODE = '42501';
  END IF;

  SELECT jsonb_build_object(
    'entity', (SELECT jsonb_build_object(
        'id', l.id, 'name', l.name, 'status', l.status, 'created_at', l.created_at,
        'sector', s.name, 'sub_sector', ss.name, 'lead_regulator', r.name)
      FROM public.licensees l
      LEFT JOIN public.sectors s ON s.id = l.sector_id
      LEFT JOIN public.sub_sectors ss ON ss.id = l.sub_sector_id
      LEFT JOIN public.regulators r ON r.id = l.lead_regulator_id
      WHERE l.id = _entity_id),
    'licences', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'id', li.id, 'license_number', li.license_number, 'license_type', li.license_type,
        'status', li.status, 'issued_at', li.issued_at, 'valid_from', li.valid_from,
        'valid_until', li.valid_until) ORDER BY li.issued_at DESC NULLS LAST)
      FROM public.licenses li
      WHERE li.id = (SELECT license_id FROM public.licensees WHERE id = _entity_id)
         OR li.holder_id = _entity_id), '[]'::jsonb),
    'appointments', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'id', a.id, 'person', p.display_name, 'role', rt.label,
        'is_executive', a.is_executive, 'status', a.status,
        'approval_status', a.regulatory_approval_status,
        'effective_from', a.effective_from) ORDER BY rt.sort_order, p.display_name)
      FROM public.entity_appointments a
      JOIN public.parties p ON p.id = a.person_party_id
      LEFT JOIN public.role_types rt ON rt.id = a.role_type_id
      WHERE a.entity_id = _entity_id AND a.superseded_at IS NULL
        AND (a.effective_to IS NULL OR a.effective_to > now())), '[]'::jsonb),
    'members', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'id', m.id, 'full_name', pr.full_name, 'email', pr.email,
        'role', mr.label, 'is_primary', mr.is_primary_representative,
        'status', m.status, 'approved_at', m.approved_at) ORDER BY mr.is_primary_representative DESC, pr.full_name)
      FROM public.entity_user_memberships m
      LEFT JOIN public.profiles pr ON pr.id = m.user_id
      LEFT JOIN public.entity_membership_roles mr ON mr.id = m.membership_role_id
      WHERE m.entity_id = _entity_id AND m.status IN ('APPROVED','PENDING','VERIFIED')
        AND (m.effective_to IS NULL OR m.effective_to > now())), '[]'::jsonb)
  ) INTO v;
  RETURN v;
END $function$;

CREATE OR REPLACE FUNCTION public.entity_structure_can_view(_entity_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RETURN false; END IF;
  RETURN public.has_permission(v_uid,'entity_membership','view')
      OR public.has_permission(v_uid,'license_management','view')
      OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                  WHERE (m.user_id = v_uid AND m.entity_id = _entity_id AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
END $function$;

CREATE OR REPLACE FUNCTION public.entity_structure_overview(_entity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); v_out jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF NOT (
    public.has_permission(v_uid, 'entity_membership', 'view')
    OR public.has_permission(v_uid, 'license_management', 'view')
    OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                WHERE (m.user_id = v_uid AND m.entity_id = _entity_id AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
  ) THEN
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

CREATE OR REPLACE FUNCTION public.external_user_entity_ids(_user_id uuid)
 RETURNS SETOF uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT entity_id FROM public.entity_user_access
    WHERE (user_id = _user_id AND is_active = true AND entity_id IS NOT NULL) AND public.entity_link_current(is_active, start_date, end_date)
  UNION
  SELECT licensee_id FROM public.profiles
    WHERE id = _user_id AND licensee_id IS NOT NULL;
$function$;

CREATE OR REPLACE FUNCTION public.finalize_complaint_with_attachments(p_complaint_id uuid, p_file_upload_ids uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text := coalesce(nullif(current_setting('request.jwt.claims', true),'')::jsonb->>'role','');
  v_trusted boolean := (v_uid IS NULL AND v_role IN ('service_role',''));
  v_complaint record;
  v_file record;
  v_results jsonb := '[]'::jsonb;
  v_linked int := 0;
  v_failed int := 0;
  v_id uuid;
BEGIN
  IF v_uid IS NULL AND NOT v_trusted THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'AUTH_REQUIRED';
  END IF;

  SELECT id, regulator_id, complainant_id, licensee_id, intake_source
    INTO v_complaint
    FROM public.complaints
   WHERE id = p_complaint_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'COMPLAINT_NOT_FOUND';
  END IF;

  -- Trusted server-side public intake may only finalise public complaints.
  IF v_trusted THEN
    IF coalesce(v_complaint.intake_source,'') NOT IN ('public','consumer_portal') THEN
      RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'NOT_AUTHORIZED_FOR_COMPLAINT';
    END IF;
  ELSIF NOT (
    v_complaint.complainant_id = v_uid
    OR public.has_role(v_uid, 'admin'::app_role)
    OR public.has_role(v_uid, 'staff'::app_role)
    OR EXISTS (
      SELECT 1 FROM public.entity_user_access eua
       WHERE (eua.user_id = v_uid AND eua.entity_id = v_complaint.licensee_id) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)
    )
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'NOT_AUTHORIZED_FOR_COMPLAINT';
  END IF;

  IF p_file_upload_ids IS NULL OR array_length(p_file_upload_ids, 1) IS NULL THEN
    RETURN jsonb_build_object('linked', 0, 'failed', 0, 'results', '[]'::jsonb);
  END IF;

  FOREACH v_id IN ARRAY p_file_upload_ids LOOP
    BEGIN
      SELECT id, uploaded_by, file_name, entity_type, entity_id, is_quarantined
        INTO v_file
        FROM public.file_uploads
       WHERE id = v_id
       FOR UPDATE;

      IF NOT FOUND THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_NOT_FOUND');
        CONTINUE;
      END IF;

      IF NOT v_trusted AND v_file.uploaded_by IS DISTINCT FROM v_uid THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'NOT_FILE_OWNER');
        CONTINUE;
      END IF;

      IF v_file.is_quarantined THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_QUARANTINED');
        CONTINUE;
      END IF;

      IF v_file.entity_type IS NOT NULL AND v_file.entity_type NOT IN ('complaint','general','staging')
         OR (v_file.entity_type = 'complaint' AND v_file.entity_id IS NOT NULL AND v_file.entity_id <> p_complaint_id::text)
      THEN
        v_failed := v_failed + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', 'FILE_ALREADY_LINKED');
        CONTINUE;
      END IF;

      IF EXISTS (
        SELECT 1 FROM public.complaint_evidence
         WHERE complaint_id = p_complaint_id AND file_upload_id = v_id
      ) THEN
        v_linked := v_linked + 1;
        v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', true, 'idempotent', true);
        CONTINUE;
      END IF;

      INSERT INTO public.complaint_evidence (complaint_id, file_upload_id, label, uploaded_by, finalized_at)
      VALUES (p_complaint_id, v_id, v_file.file_name, v_uid, now());

      UPDATE public.file_uploads
         SET entity_type = 'complaint',
             entity_id = p_complaint_id::text,
             updated_at = now()
       WHERE id = v_id;

      v_linked := v_linked + 1;
      v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', true);
    EXCEPTION WHEN OTHERS THEN
      v_failed := v_failed + 1;
      v_results := v_results || jsonb_build_object('file_upload_id', v_id, 'ok', false, 'error', SQLERRM);
    END;
  END LOOP;

  RETURN jsonb_build_object('linked', v_linked, 'failed', v_failed, 'results', v_results);
END;
$function$;

CREATE OR REPLACE FUNCTION public.is_primary_user_of(_entity_id uuid, _user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_access
    WHERE (entity_id = _entity_id AND user_id = _user_id
      AND access_type = 'primary_user' AND is_active = true) AND public.entity_link_current(is_active, start_date, end_date)
  );
$function$;

CREATE OR REPLACE FUNCTION public.is_prudential_action_entity_user(_user uuid, _action_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.prudential_actions a
     WHERE a.id = _action_id
       AND (
         a.entity_owner_user_id = _user
         OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                     WHERE (eua.entity_id = a.entity_id AND eua.user_id = _user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
         OR EXISTS (SELECT 1 FROM public.profiles p
                     WHERE p.id = _user AND p.licensee_id = a.entity_id)
       )
  );
$function$;

CREATE OR REPLACE FUNCTION public.post_license_fp_overview(_application_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app public.applications;
  v_uid uuid := auth.uid();
  v_res jsonb;
  v_staff boolean;
  v_member boolean;
  v_links jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RETURN jsonb_build_object('found', false);
  END IF;

  v_staff := public.is_fp_staff(v_uid)
             OR public.has_permission(v_uid,'application_management','view');
  v_member := v_app.applicant_id = v_uid
              OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                          WHERE (m.entity_id = v_app.entity_id AND m.user_id = v_uid
                            AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
  IF NOT (v_staff OR v_member) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  v_res := public.post_license_fp_subjects(_application_id);

  IF NOT COALESCE((v_res->>'fp_required')::boolean, false) THEN
    RETURN jsonb_build_object('found', true, 'fp_required', false,
                              'state', v_res->>'state', 'audience',
                              CASE WHEN v_staff THEN 'regulator' ELSE 'entity' END);
  END IF;

  IF NOT v_staff THEN
    RETURN jsonb_build_object('found', true, 'fp_required', true, 'audience','entity',
      'state', v_res->>'state',
      'safe_status', CASE WHEN public.post_license_fp_satisfied(_application_id)
                          THEN 'Fit & Proper assessment complete'
                          ELSE 'Fit & Proper assessment pending' END,
      'subject_count', v_res->>'required_count');
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'link_id', l.id,
           'assessment_id', a.id,
           'assessment_status', a.status,
           'assessment_type', a.assessment_type,
           'individual_id', a.individual_id,
           'subject_name', i.full_name,
           'proposed_role', COALESCE(sl.proposed_role, l.role_note),
           'provenance', sl.provenance,
           'reuse_basis', sl.reuse_basis,
           'is_required', COALESCE(l.is_required, true),
           'determination', d.outcome,
           'determined_at', d.determined_at,
           'effective_from', d.effective_from,
           'effective_to', d.effective_to,
           'is_current', d.is_current,
           'href', '/fpa/assessments/' || a.id
         ) ORDER BY i.full_name), '[]'::jsonb)
    INTO v_links
    FROM public.application_fp_links l
    JOIN public.fp_assessments a ON a.id = l.assessment_id
    LEFT JOIN public.fp_individuals i ON i.id = a.individual_id
    LEFT JOIN public.post_license_fp_subject_links sl ON sl.link_id = l.id
    LEFT JOIN LATERAL (
      SELECT outcome, determined_at, effective_from, effective_to, is_current
        FROM public.fp_determinations
       WHERE assessment_id = a.id AND is_current
       ORDER BY determined_at DESC NULLS LAST LIMIT 1) d ON true
   WHERE l.application_id = _application_id;

  RETURN jsonb_build_object('found', true, 'fp_required', true, 'audience','regulator',
    'state', v_res->>'state',
    'service_code', v_res->>'service_code',
    'service_name', v_res->>'service_name',
    'required_count', v_res->>'required_count',
    'subjects', v_res->'subjects',
    'links', v_links,
    'satisfied', public.post_license_fp_satisfied(_application_id));
END $function$;