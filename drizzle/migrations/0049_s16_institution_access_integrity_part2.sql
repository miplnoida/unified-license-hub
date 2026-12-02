CREATE OR REPLACE FUNCTION public.create_application_draft(_license_type text, _data jsonb DEFAULT '{}'::jsonb, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS applications
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_application public.applications;
  v_entity_id uuid;
  v_is_post boolean;
  v_is_staff boolean;
  v_license_id uuid := NULLIF(_data->>'license_id','')::uuid;
  v_claimed_entity uuid := NULLIF(_data->>'licensee_id','')::uuid;
  v_license_holder uuid;
  v_service_id text := NULLIF(_data->>'service_id','');
  v_applicability text;
  v_existing uuid;
  v_reg_id uuid := NULLIF(_data->>'registration_id','')::uuid;
  v_handoff record;
  v_ctx record;
  v_data jsonb := COALESCE(_data, '{}'::jsonb);
  v_regulator uuid := _regulator_id;
  v_trusted boolean := COALESCE(current_setting('app.workflow_mutation_context', true), '') = 'trusted';
  v_open_statuses text[] := ARRAY[
    'draft','in_progress','resubmission_requested','resubmission_required',
    'query_raised','returned_for_correction','info_requested'
  ];
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED: You must be signed in to create an application draft.'
      USING ERRCODE = '42501';
  END IF;

  v_is_staff := public.is_super_admin(v_uid)
                OR public.has_permission(v_uid, 'application_management', 'create');

  IF NOT (
    v_is_staff
    OR public.has_role(v_uid, 'applicant'::public.app_role)
    OR public.has_role(v_uid, 'pre_licensee'::public.app_role)
    OR public.has_role(v_uid, 'licensee_primary'::public.app_role)
    OR public.has_role(v_uid, 'licensee_secondary'::public.app_role)
  ) THEN
    RAISE EXCEPTION 'APPLICATION_CREATE_FORBIDDEN: You do not have permission to create an application draft.'
      USING ERRCODE = '42501';
  END IF;

  SELECT m.entity_id INTO v_entity_id
    FROM public.entity_user_memberships m
    JOIN public.licensees l ON l.id = m.entity_id
   WHERE (m.user_id = v_uid AND m.status = 'APPROVED' AND l.merged_into_entity_id IS NULL) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
   ORDER BY m.approved_at DESC NULLS LAST
   LIMIT 1;

  IF v_entity_id IS NULL THEN
    SELECT p.licensee_id INTO v_entity_id
      FROM public.profiles p JOIN public.licensees l ON l.id = p.licensee_id
     WHERE p.id = v_uid AND l.merged_into_entity_id IS NULL;
  END IF;

  IF v_entity_id IS NULL THEN
    SELECT l.id INTO v_entity_id
      FROM public.licensees l
     WHERE l.applicant_id = v_uid AND l.merged_into_entity_id IS NULL
     ORDER BY l.created_at
     LIMIT 1;
  END IF;

  v_is_post := (v_service_id IS NOT NULL)
               OR lower(COALESCE(_data->>'type','')) = 'post_license'
               OR v_license_id IS NOT NULL;

  IF v_is_post THEN
    v_applicability := public.post_license_service_applicability(
      NULLIF(v_service_id,'')::uuid, v_license_id
    );

    IF v_applicability <> 'OK' THEN
      RAISE EXCEPTION '%: %',
        v_applicability, public.post_license_applicability_message(v_applicability)
        USING ERRCODE = CASE
          WHEN v_applicability IN ('LICENSE_REQUIRED','LICENSE_NOT_FOUND',
                                   'POST_LICENSE_SERVICE_REQUIRED',
                                   'POST_LICENSE_SERVICE_NOT_FOUND') THEN '22023'
          ELSE '42501'
        END;
    END IF;

    SELECT * INTO v_ctx
      FROM public.resolve_post_license_intake_context(v_license_id, v_service_id::uuid);
    IF v_ctx.entity_id IS NULL THEN
      RAISE EXCEPTION 'LICENSE_NOT_FOUND: The selected licence could not be found.'
        USING ERRCODE = '22023';
    END IF;
    v_license_holder := v_ctx.entity_id;

    IF v_claimed_entity IS NOT NULL AND v_claimed_entity IS DISTINCT FROM v_license_holder THEN
      RAISE EXCEPTION 'LICENSE_ENTITY_MISMATCH: The selected licence does not belong to the selected entity.'
        USING ERRCODE = '42501';
    END IF;
    v_entity_id := v_license_holder;

    v_data := v_data || jsonb_build_object(
      'type', 'post_license',
      'license_id', v_license_id,
      'service_id', v_service_id,
      'licensee_id', v_entity_id,
      'sector_id', v_ctx.sector_id,
      'sub_sector_id', v_ctx.sub_sector_id,
      'category_id', v_ctx.category_id
    );
    v_regulator := COALESCE(v_regulator, v_ctx.regulator_id);

    IF NOT v_is_staff THEN
      IF NOT public.can_act_on_specific_license(v_license_id, v_license_holder, NULL, NULL, NULL)
         AND NOT COALESCE((
           v_data->>'is_renewal' = 'true'
           AND v_data->>'renewal_of_license_id' = v_license_id::text
           AND public.post_license_service_applicability(v_service_id::uuid, v_license_id) = 'OK'
           AND EXISTS (SELECT 1 FROM public.services s WHERE s.id = v_service_id::uuid AND s.name = 'Renew')
           AND EXISTS (
             SELECT 1 FROM public.licensees e
             WHERE e.id = v_license_holder AND e.merged_into_entity_id IS NULL
               AND (e.applicant_id = v_uid
                    OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = v_uid AND p.licensee_id = e.id)
                    OR EXISTS (SELECT 1 FROM public.entity_user_memberships m WHERE (m.user_id = v_uid AND m.entity_id = e.id AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
                    OR public.can_current_user_access_licensee(e.id, v_ctx.sector_id))
           )
           AND EXISTS (
             SELECT 1 FROM public.licenses l WHERE l.id = v_license_id
               AND lower(trim(l.status)) IN ('active','approved','issued','valid','in_good_standing','expired')
               AND l.valid_until IS NOT NULL
               AND CURRENT_DATE > l.valid_until::date + public.license_grace_days(l.sector_id,l.sub_sector_id,l.category_id)
           )
         ), false) THEN
        RAISE EXCEPTION 'LICENSE_ENTITLEMENT_REQUIRED: Post-licence services are only available for a licence that is approved, issued and in good standing for this sector.'
          USING ERRCODE = '42501';
      END IF;
    END IF;

    PERFORM pg_advisory_xact_lock(
      hashtextextended('post_license_request:' || v_license_id::text || ':' || v_service_id, 0)
    );

    SELECT a.id INTO v_existing
      FROM public.applications a
     WHERE COALESCE(a.data->>'license_id','') = v_license_id::text
       AND COALESCE(a.data->>'service_id','') = v_service_id
       AND a.status = ANY (public.post_license_open_statuses())
     ORDER BY a.created_at
     LIMIT 1;

    IF v_existing IS NOT NULL THEN
      RAISE EXCEPTION 'DUPLICATE_POST_LICENSE_REQUEST: %', v_existing
        USING ERRCODE = 'unique_violation',
              HINT = v_existing::text;
    END IF;
  ELSE
    IF NOT v_trusted THEN
      IF v_reg_id IS NULL THEN
        SELECT h.registration_id INTO v_reg_id
          FROM public.registration_licensing_handoffs h
          JOIN public.registrations r ON r.id = h.registration_id
         WHERE r.user_id = v_uid AND lower(r.status) = 'approved'
         ORDER BY h.created_at DESC
         LIMIT 1;
      END IF;

      IF v_reg_id IS NULL THEN
        RAISE EXCEPTION 'REGISTRATION_HANDOFF_REQUIRED: A new licence application requires an approved registration handoff.'
          USING ERRCODE = '42501';
      END IF;

      SELECT h.*, r.status AS reg_status, r.user_id AS reg_user
        INTO v_handoff
        FROM public.registration_licensing_handoffs h
        JOIN public.registrations r ON r.id = h.registration_id
       WHERE h.registration_id = v_reg_id
       ORDER BY h.created_at DESC
       LIMIT 1;

      IF NOT FOUND OR lower(COALESCE(v_handoff.reg_status,'')) <> 'approved' THEN
        RAISE EXCEPTION 'REGISTRATION_HANDOFF_REQUIRED: A new licence application requires an approved registration handoff.'
          USING ERRCODE = '42501';
      END IF;

      IF NOT v_is_staff AND v_handoff.reg_user IS DISTINCT FROM v_uid THEN
        RAISE EXCEPTION 'REGISTRATION_HANDOFF_FORBIDDEN: This registration handoff does not belong to you.'
          USING ERRCODE = '42501';
      END IF;

      -- Resume ONLY an application that is still open for editing. A withdrawn,
      -- rejected, cancelled, approved or already-submitted attempt is left
      -- untouched and a new attempt is created and linked below.
      SELECT a.* INTO v_application
        FROM public.registration_licensing_handoffs h
        JOIN public.applications a ON a.id = h.application_id
       WHERE h.registration_id = v_reg_id
         AND lower(COALESCE(a.status,'draft')) = ANY (v_open_statuses)
       ORDER BY a.updated_at DESC NULLS LAST, a.created_at DESC
       LIMIT 1;

      IF FOUND THEN
        RETURN v_application;
      END IF;
    END IF;
  END IF;

  INSERT INTO public.applications (
    applicant_id, license_type, status, data, regulator_id, entity_id
  )
  VALUES (
    v_uid,
    COALESCE(NULLIF(trim(_license_type), ''), 'Application'),
    'draft',
    v_data || CASE WHEN v_reg_id IS NOT NULL
      THEN jsonb_build_object('registration_id', v_reg_id) ELSE '{}'::jsonb END,
    v_regulator,
    v_entity_id
  )
  RETURNING * INTO v_application;

  IF NOT v_is_post AND v_reg_id IS NOT NULL THEN
    INSERT INTO public.registration_licensing_handoffs
      (registration_id, application_id, registration_reference, detail)
    SELECT v_reg_id, v_application.id, r.registration_reference,
           jsonb_build_object('license_type', v_application.license_type,
                              'source', 'create_application_draft')
      FROM public.registrations r
     WHERE r.id = v_reg_id
    ON CONFLICT (registration_id, application_id) DO NOTHING;
  END IF;

  RETURN v_application;
END $function$;

CREATE OR REPLACE FUNCTION public.entity_access_is_member(_uid uuid, _entity uuid, _primary_only boolean DEFAULT false)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (SELECT 1 FROM entity_user_memberships m JOIN entity_membership_roles r ON r.id = m.membership_role_id
    WHERE (m.user_id = _uid AND m.entity_id = _entity AND m.status = 'APPROVED'
      AND (m.effective_to IS NULL OR m.effective_to > now())
      AND (NOT _primary_only OR r.is_primary_representative)) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
$function$;

CREATE OR REPLACE FUNCTION public.entity_external_read_access(_user_id uuid, _entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT _user_id IS NOT NULL AND _entity_id IS NOT NULL AND (
    EXISTS (
      SELECT 1 FROM public.entity_user_access ea
      WHERE (ea.user_id = _user_id
        AND ea.entity_id = _entity_id
        AND ea.is_active = true
        AND (ea.end_date IS NULL OR ea.end_date >= CURRENT_DATE)) AND public.entity_link_current(ea.is_active, ea.start_date, ea.end_date)
    )
    OR public.entity_membership_capability(_user_id, _entity_id, 'returns.view')
  );
$function$;

CREATE OR REPLACE FUNCTION public.entity_license_entitlements(target_licensee_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(license_id uuid, licensee_id uuid, licensee_name text, license_number text, license_type text, status text, effective_status text, regulator_id uuid, sector_id uuid, sector_name text, sub_sector_id uuid, sub_sector_name text, category_id uuid, category_name text, issued_at timestamp with time zone, valid_until timestamp with time zone, grace_period_days integer, grace_ends_on date, in_grace_period boolean, is_eligible_for_new_activity boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RETURN;
  END IF;

  IF target_licensee_id IS NOT NULL
     AND NOT public.can_current_user_access_licensee(target_licensee_id, NULL)
     AND NOT public.is_super_admin(v_uid)
     AND NOT public.has_permission(v_uid, 'license_management', 'view') THEN
    RETURN;
  END IF;

  RETURN QUERY
  WITH scoped_entities AS (
    SELECT target_licensee_id AS id WHERE target_licensee_id IS NOT NULL
    UNION
    SELECT p.licensee_id FROM public.profiles p
     WHERE target_licensee_id IS NULL AND p.id = v_uid AND p.licensee_id IS NOT NULL
    UNION
    SELECT m.entity_id FROM public.entity_user_memberships m
     WHERE (target_licensee_id IS NULL AND m.user_id = v_uid AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
    UNION
    SELECT l.id FROM public.licensees l
     WHERE target_licensee_id IS NULL AND l.applicant_id = v_uid
  ),
  candidate AS (
    -- licences linked to one of the caller's entities
    SELECT lic.*, e.id AS ent_id
      FROM public.licenses lic
      JOIN scoped_entities e ON e.id = lic.holder_id
    UNION
    SELECT lic.*, lse.id AS ent_id
      FROM public.licenses lic
      JOIN public.licensees lse ON lse.license_id = lic.id
      JOIN scoped_entities e ON e.id = lse.id
    UNION
    SELECT lic.*, el.entity_id AS ent_id
      FROM public.licenses lic
      JOIN public.entity_licenses el ON el.license_id = lic.id
      JOIN scoped_entities e ON e.id = el.entity_id
    UNION
    -- licences held personally by the caller (applicant that later got licensed)
    SELECT lic.*, NULL::uuid AS ent_id
      FROM public.licenses lic
     WHERE target_licensee_id IS NULL AND lic.holder_id = v_uid
    UNION
    SELECT lic.*, NULL::uuid AS ent_id
      FROM public.licenses lic
      JOIN public.applications a ON a.id = lic.application_id
     WHERE target_licensee_id IS NULL AND a.applicant_id = v_uid
  ),
  dedup AS (
    SELECT DISTINCT ON (c.id) c.*
      FROM candidate c
     ORDER BY c.id, c.ent_id NULLS LAST
  ),
  computed AS (
    SELECT d.*,
           lower(trim(COALESCE(d.status, ''))) AS norm_status,
           public.license_grace_days(d.sector_id, d.sub_sector_id, d.category_id) AS gdays
      FROM dedup d
  )
  SELECT
    c.id,
    c.ent_id,
    lse.name,
    c.license_number,
    c.license_type,
    c.status,
    CASE
      WHEN c.norm_status IN ('suspended','revoked','cancelled','canceled','inactive','expired') THEN c.norm_status
      WHEN c.valid_until IS NOT NULL
           AND CURRENT_DATE > (c.valid_until::date + c.gdays) THEN 'expired'
      WHEN c.valid_until IS NOT NULL AND CURRENT_DATE > c.valid_until::date THEN 'active_grace'
      WHEN c.norm_status IN ('active','approved','issued','valid','in_good_standing') THEN 'active'
      ELSE COALESCE(NULLIF(c.norm_status,''), 'pending')
    END::text,
    c.regulator_id,
    c.sector_id, s.name,
    c.sub_sector_id, ss.name,
    c.category_id, cat.name,
    c.issued_at,
    c.valid_until,
    c.gdays,
    CASE WHEN c.valid_until IS NOT NULL THEN (c.valid_until::date + c.gdays) ELSE NULL END,
    (c.valid_until IS NOT NULL
      AND CURRENT_DATE > c.valid_until::date
      AND CURRENT_DATE <= (c.valid_until::date + c.gdays)),
    (
      c.norm_status IN ('active','approved','issued','valid','in_good_standing')
      AND (c.valid_until IS NULL OR CURRENT_DATE <= (c.valid_until::date + c.gdays))
    )
    FROM computed c
    LEFT JOIN public.licensees lse ON lse.id = c.ent_id
    LEFT JOIN public.sectors s ON s.id = c.sector_id
    LEFT JOIN public.sub_sectors ss ON ss.id = c.sub_sector_id
    LEFT JOIN public.categories cat ON cat.id = c.category_id
   ORDER BY 20 DESC, c.issued_at DESC NULLS LAST;
END $function$;

CREATE OR REPLACE FUNCTION public.entity_membership_capability(_user_id uuid, _entity_id uuid, _capability text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH normalized AS (
    SELECT CASE _capability
             WHEN 'returns.view' THEN 'view_status'
             WHEN 'returns.submit' THEN 'submit'
             WHEN 'returns.respond' THEN 'respond_rfi'
             ELSE _capability
           END AS cap
  )
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
      JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
      LEFT JOIN public.entity_membership_role_permissions p ON p.membership_role_id = r.id
      CROSS JOIN normalized n
     WHERE (m.user_id = _user_id
       AND m.entity_id = _entity_id
       AND m.status = 'APPROVED'
       AND (m.effective_to IS NULL OR m.effective_to > now())
       AND (p.capability = n.cap OR r.is_primary_representative)) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
  );
$function$;