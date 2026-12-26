-- A right on returns counts for staff inside their regulators, and for an institution's user only for the institutions
-- they belong to. Until now the older-returns rules accepted the right alone from an institution user, and treated any
-- member of staff as if they belonged to every institution.
CREATE FUNCTION public.module_right_covers(_user uuid, _entity uuid, _modules text[]) RETURNS boolean
 LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $f$
 SELECT _user IS NOT NULL AND (public.is_super_admin(_user) OR (_entity IS NOT NULL AND CASE WHEN public.is_internal_staff(_user)
   THEN public.module_entity_in_scope(_user, _entity, _modules) ELSE public.external_user_belongs_to_entity(_user, _entity) END)) $f$;
REVOKE ALL ON FUNCTION public.module_right_covers(uuid,uuid,text[]) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.module_right_covers(uuid,uuid,text[]) TO authenticated, service_role;


CREATE OR REPLACE FUNCTION public.has_portal_capability(_user_id uuid, _entity_id uuid, _area portal_area, _capability text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_module text;
  v_action text;
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF auth.uid() IS NOT NULL AND auth.uid() <> _user_id AND NOT public.is_internal_staff_user(auth.uid()) THEN
    RETURN false;
  END IF;
  IF public.is_super_admin(_user_id) OR public.has_role(_user_id, 'super_admin'::app_role) THEN
    RETURN true;
  END IF;
  -- Staff act for an institution only inside their own regulators.
  IF public.is_internal_staff_user(_user_id) THEN
    RETURN _entity_id IS NULL OR public.institution_in_scope(_user_id, _entity_id, 'case');
  END IF;

  v_module := CASE _area
    WHEN 'licensing'        THEN 'licensing'
    WHEN 'returns'          THEN 'returns_management'
    WHEN 'complaints'       THEN 'complaint_management'
    WHEN 'fp_declarations'  THEN 'fit_and_proper'
  END;

  v_action := CASE _capability
    WHEN 'can_submit'                  THEN 'submit'
    WHEN 'can_submit_returns'          THEN 'submit'
    WHEN 'can_submit_complaints'       THEN 'submit'
    WHEN 'can_submit_fp_declarations'  THEN 'submit'
    WHEN 'can_upload_documents'        THEN 'upload_documents'
    WHEN 'can_view_status'             THEN 'view_status'
    WHEN 'can_respond_rfi'             THEN 'respond_rfi'
    ELSE _capability
  END;

  RETURN public.sec_has_permission(_user_id, v_module, v_action)
     AND (_entity_id IS NULL OR public.external_user_belongs_to_entity(_user_id, _entity_id));
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_read_return_filed_row(_user_id uuid, _entity_id uuid, _on_behalf_of_licensee_id uuid, _created_by uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE s_id uuid; lic uuid := COALESCE(_entity_id, _on_behalf_of_licensee_id);
BEGIN
  IF _user_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'view_all_entities') AND (lic IS NULL OR public.module_right_covers(_user_id,lic,ARRAY['returns_management'])) THEN RETURN true; END IF;
  IF _created_by = _user_id THEN RETURN true; END IF;
  IF lic IS NOT NULL THEN
    SELECT sector_id INTO s_id FROM public.licensees WHERE id = lic;
    IF public.has_scoped_permission(_user_id, 'returns_management', 'view', lic, s_id, _created_by) AND public.module_right_covers(_user_id,lic,ARRAY['returns_management']) THEN RETURN true; END IF;
  END IF;
  IF public.user_has_entity_assignment(_user_id, _entity_id)
     OR public.user_has_entity_assignment(_user_id, _on_behalf_of_licensee_id) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id AND p.licensee_id IS NOT NULL
             AND (p.licensee_id = _entity_id OR p.licensee_id = _on_behalf_of_licensee_id)) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.entity_user_access eua
             WHERE (eua.user_id = _user_id AND eua.is_active = true
               AND (eua.end_date IS NULL OR eua.end_date > now())
               AND eua.entity_id = ANY (ARRAY[_entity_id, _on_behalf_of_licensee_id])) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)) THEN RETURN true; END IF;
  IF EXISTS (SELECT 1 FROM public.ppoc_mapped_licensee_ids(_user_id) AS m(licensee_id)
             WHERE m.licensee_id = _entity_id OR m.licensee_id = _on_behalf_of_licensee_id) THEN RETURN true; END IF;
  IF _return_id IS NOT NULL AND NOT public.is_internal_staff(_user_id) AND (
       public.external_can_access_return_filed(_user_id, _return_id, 'can_view_status')
    OR public.external_can_access_return_filed(_user_id, _return_id, 'can_submit_returns')
  ) THEN RETURN true; END IF;
  RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_mutate_return_filed(_user_id uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE r public.returns_filed%ROWTYPE; editable_statuses text[] := ARRAY['TEMP','WIP','TBR'];
BEGIN
  IF _user_id IS NULL OR _return_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;
  IF public.has_permission(_user_id, 'returns_management', 'edit') AND EXISTS (SELECT 1 FROM public.returns_filed x
       WHERE x.id = _return_id AND public.module_right_covers(_user_id, COALESCE(x.entity_id, x.on_behalf_of_licensee_id), ARRAY['returns_management'])) THEN RETURN true; END IF;
  SELECT * INTO r FROM public.returns_filed WHERE id = _return_id;
  IF NOT FOUND THEN RETURN false; END IF;
  IF (r.workflow_status::text = ANY (editable_statuses)) THEN
    IF r.created_by = _user_id THEN RETURN true; END IF;
    IF EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = _user_id AND p.licensee_id IS NOT NULL
               AND (p.licensee_id = r.entity_id OR p.licensee_id = r.on_behalf_of_licensee_id))
      THEN RETURN true; END IF;
    IF EXISTS (SELECT 1 FROM public.ppoc_mapped_licensee_ids(_user_id) AS m(licensee_id)
               WHERE m.licensee_id = r.entity_id OR m.licensee_id = r.on_behalf_of_licensee_id)
      THEN RETURN true; END IF;
    IF NOT public.is_internal_staff(_user_id) AND public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns')
      THEN RETURN true; END IF;
  END IF;
  RETURN false;
END $function$;

CREATE OR REPLACE FUNCTION public.can_view_return_filed(_user_id uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.returns_filed r
    LEFT JOIN public.profiles p ON p.id = _user_id
    WHERE r.id = _return_id
      AND (
        r.created_by = _user_id
        OR public.can_view_entity_returns(_user_id, r.entity_id, r.workflow_status::text, r.status)
        OR public.can_view_entity_returns(_user_id, r.on_behalf_of_licensee_id, r.workflow_status::text, r.status)
        OR (
          p.licensee_id IS NOT NULL
          AND (p.licensee_id = r.entity_id OR p.licensee_id = r.on_behalf_of_licensee_id)
        )
        OR r.entity_id IN (SELECT public.ppoc_mapped_licensee_ids(_user_id))
        OR r.on_behalf_of_licensee_id IN (SELECT public.ppoc_mapped_licensee_ids(_user_id))
        OR (NOT public.is_internal_staff(_user_id) AND public.external_can_access_return_filed(_user_id, r.id, 'can_submit_returns'::text))
        OR (NOT public.is_internal_staff(_user_id) AND public.external_can_access_return_filed(_user_id, r.id, 'can_view_status'::text))
        OR EXISTS (
          SELECT 1
          FROM public.workflow_instances wi
          JOIN public.approval_steps s ON s.id = wi.current_step_id
          WHERE wi.entity_type IN ('return', 'returns_filed', 'return_filed')
            AND wi.entity_id = r.id
            AND wi.status = 'active'
            AND (
              (
                s.approver_type = 'specific_users'
                AND EXISTS (
                  SELECT 1
                  FROM jsonb_array_elements_text(COALESCE(s.approver_config->'user_ids', '[]'::jsonb)) AS assigned(user_id)
                  WHERE assigned.user_id = _user_id::text
                )
              )
              OR (
                s.approver_type = 'role_based_user'
                AND s.approver_role_id IN (
                  SELECT udr.role_id
                  FROM public.user_dynamic_roles udr
                  WHERE udr.user_id = _user_id
                )
              )
              OR (
                s.approver_role IS NOT NULL
                AND p.role::text = s.approver_role::text
              )
            )
        )
      )
  );
$function$;

CREATE OR REPLACE FUNCTION public.import_return_form_data(_return_id uuid, _strategy text, _rows jsonb)
 RETURNS TABLE(values_written integer, forms_touched uuid[])
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_row JSONB;
  v_form_id UUID;
  v_version_id UUID;
  v_field_id TEXT;
  v_field_name TEXT;
  v_field_value TEXT;
  v_existing TEXT;
  v_written INT := 0;
  v_forms UUID[] := '{}';
  v_authorized BOOLEAN;
BEGIN
  PERFORM public.return_filed_require(_return_id);
  IF _strategy NOT IN ('replace','fill_blanks') THEN
    RAISE EXCEPTION 'invalid strategy %', _strategy USING ERRCODE = '22023';
  END IF;

  SELECT EXISTS(
    SELECT 1 FROM public.returns_filed r
    LEFT JOIN public.profiles p ON p.id = auth.uid()
    WHERE r.id = _return_id
      AND (
        (p.licensee_id IS NOT NULL
          AND (p.licensee_id = r.entity_id OR p.licensee_id = r.on_behalf_of_licensee_id))
        OR r.entity_id IN (SELECT ppoc_mapped_licensee_ids(auth.uid()))
        OR r.on_behalf_of_licensee_id IN (SELECT ppoc_mapped_licensee_ids(auth.uid()))
        OR (NOT public.is_internal_staff(auth.uid()) AND public.external_can_access_return_filed(auth.uid(), r.id, 'can_submit_returns'))
        OR has_role(auth.uid(), 'admin'::app_role)
        OR has_role(auth.uid(), 'super_admin'::app_role)
      )
  ) INTO v_authorized;

  IF NOT v_authorized THEN
    RAISE EXCEPTION 'not authorized to import into this return' USING ERRCODE = '42501';
  END IF;

  FOR v_row IN SELECT * FROM jsonb_array_elements(_rows)
  LOOP
    v_form_id := (v_row->>'form_id')::UUID;
    v_version_id := NULLIF(v_row->>'form_version_id','')::UUID;
    v_field_id := v_row->>'field_id';
    v_field_name := v_row->>'field_name';
    v_field_value := v_row->>'field_value';

    IF v_form_id IS NULL OR v_field_id IS NULL OR v_field_name IS NULL THEN
      CONTINUE;
    END IF;

    IF _strategy = 'fill_blanks' THEN
      SELECT field_value INTO v_existing
      FROM public.return_form_data
      WHERE return_id = _return_id AND form_id = v_form_id AND field_id = v_field_id;
      IF v_existing IS NOT NULL AND v_existing <> '' THEN
        CONTINUE;
      END IF;
    END IF;

    INSERT INTO public.return_form_data
      (return_id, form_id, field_id, field_name, field_value, form_version_id)
    VALUES
      (_return_id, v_form_id, v_field_id, v_field_name, COALESCE(v_field_value,''), v_version_id)
    ON CONFLICT (return_id, form_id, field_id)
    DO UPDATE SET
      field_value = EXCLUDED.field_value,
      field_name = EXCLUDED.field_name,
      form_version_id = COALESCE(EXCLUDED.form_version_id, public.return_form_data.form_version_id),
      updated_at = now();

    v_written := v_written + 1;
    IF NOT (v_form_id = ANY(v_forms)) THEN
      v_forms := array_append(v_forms, v_form_id);
    END IF;
  END LOOP;

  values_written := v_written;
  forms_touched := v_forms;
  RETURN NEXT;
END;
$function$;

CREATE OR REPLACE FUNCTION public.legacy_return_can_file(_uid uuid, _entity_id uuid, _on_behalf uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF _uid IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_uid) THEN RETURN true; END IF;
  IF public.has_permission(_uid, 'returns_management', 'submit') AND public.is_internal_staff(_uid) AND public.module_entity_in_scope(_uid, COALESCE(_entity_id, _on_behalf), ARRAY['returns_management']) THEN RETURN true; END IF;
  IF _entity_id IS NOT NULL AND _entity_id IN (SELECT public.external_user_entity_ids(_uid))
     AND public.returns_entitlement_ok(_uid, _entity_id) THEN RETURN true; END IF;
  IF _on_behalf IS NOT NULL AND _on_behalf IN (SELECT public.ppoc_mapped_licensee_ids(_uid))
     AND public.returns_entitlement_ok(_uid, _on_behalf) THEN RETURN true; END IF;
  IF _entity_id IS NOT NULL AND _entity_id IN (SELECT public.ppoc_mapped_licensee_ids(_uid))
     AND public.returns_entitlement_ok(_uid, _entity_id) THEN RETURN true; END IF;
  RETURN false;
END; $function$;

CREATE OR REPLACE FUNCTION public.can_read_compliance_return(_user uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _return_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'view_all_entities')
         AND EXISTS (SELECT 1 FROM public.compliance_returns r WHERE r.id = _return_id
           AND (public.module_right_covers(_user, COALESCE(r.on_behalf_of_licensee_id, public.entity_for_license(r.license_id)), ARRAY['compliance_management','returns_management'])
                OR public.license_case_in_scope(_user, r.license_id))) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'view')
         AND NOT public.has_external_role(_user)
         AND EXISTS (SELECT 1 FROM public.compliance_returns r WHERE r.id = _return_id
           AND (public.module_right_covers(_user, COALESCE(r.on_behalf_of_licensee_id, public.entity_for_license(r.license_id)), ARRAY['compliance_management','returns_management'])
                OR public.license_case_in_scope(_user, r.license_id))) THEN true
    WHEN EXISTS (
      SELECT 1 FROM public.compliance_returns r
      WHERE r.id = _return_id
        AND (
          r.submitter_id = _user
          OR r.on_behalf_of_licensee_id IN (SELECT public.ppoc_mapped_licensee_ids(_user))
          OR r.license_id IN (SELECT public.ppoc_accessible_license_ids(_user))
        )
    ) THEN true
    WHEN public.has_external_role(_user)
         AND (public.external_can_access_compliance_return(_user, _return_id, 'can_view_status')
              OR public.external_can_access_compliance_return(_user, _return_id, 'can_submit_returns'))
      THEN true
    ELSE false
  END;
$function$;

CREATE OR REPLACE FUNCTION public.can_mutate_compliance_return(_user uuid, _return_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _return_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'edit')
         AND EXISTS (SELECT 1 FROM public.compliance_returns r WHERE r.id = _return_id
           AND (public.module_right_covers(_user, COALESCE(r.on_behalf_of_licensee_id, public.entity_for_license(r.license_id)), ARRAY['compliance_management','returns_management'])
                OR public.license_case_in_scope(_user, r.license_id))) THEN true
    WHEN public.has_permission(_user, 'compliance_management', 'workflow_action')
         AND EXISTS (SELECT 1 FROM public.compliance_returns r WHERE r.id = _return_id
           AND (public.module_right_covers(_user, COALESCE(r.on_behalf_of_licensee_id, public.entity_for_license(r.license_id)), ARRAY['compliance_management','returns_management'])
                OR public.license_case_in_scope(_user, r.license_id))) THEN true
    WHEN EXISTS (
      SELECT 1 FROM public.compliance_returns r
      WHERE r.id = _return_id
        AND r.submitter_id = _user
        AND r.status = ANY (ARRAY['draft','pending','resubmission_requested','rejected'])
    ) THEN true
    WHEN public.has_external_role(_user)
         AND public.external_can_access_compliance_return(_user, _return_id, 'can_submit_returns')
      THEN true
    ELSE false
  END;
$function$;

CREATE OR REPLACE FUNCTION public.returns_rebase_filing_currency(_filing_id uuid, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_uid uuid := auth.uid(); f record; v_res jsonb; v_old text;
BEGIN
  IF _reason IS NULL OR length(btrim(_reason)) < 10 THEN
    RAISE EXCEPTION 'RETURN_CURRENCY_REBASE_REASON_REQUIRED' USING ERRCODE='22023';
  END IF;
  SELECT fi.*, p.period_end INTO f
    FROM public.return_filings fi JOIN public.reporting_periods p ON p.id = fi.reporting_period_id
   WHERE fi.id = _filing_id FOR UPDATE OF fi;
  IF f.id IS NULL THEN RAISE EXCEPTION 'RETURN_FILING_NOT_FOUND' USING ERRCODE='P0002'; END IF;
  IF NOT (public.is_super_admin(v_uid)
          OR public.has_permission(v_uid,'returns_management','edit')
          OR public.has_permission(v_uid,'licensee_management','edit')) THEN
    RAISE EXCEPTION 'RETURN_CURRENCY_REBASE_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF NOT public.module_right_covers(v_uid, f.entity_id, ARRAY['returns_management','licensee_management']) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
  IF f.status <> 'DRAFT' THEN
    RAISE EXCEPTION 'RETURN_CURRENCY_REBASE_ONLY_DRAFT' USING ERRCODE='42501';
  END IF;
  v_old := f.reporting_currency;
  v_res := public.entity_reporting_currency_resolve(f.entity_id, f.period_end, f.return_definition_id, NULL);
  UPDATE public.return_filings
     SET reporting_currency = v_res->>'currency',
         currency_source = v_res->>'source',
         entity_currency_profile_id = NULLIF(v_res->>'entity_currency_profile_id','')::uuid,
         currency_as_of = f.period_end,
         monetary_config_id = NULLIF(v_res->>'monetary_config_id','')::uuid,
         regulator_id = NULLIF(v_res->>'regulator_id','')::uuid,
         regulator_source = v_res->>'regulator_source',
         currency_snapshot_at = now()
   WHERE id = _filing_id;
  PERFORM public.create_audit_log('return_filing', _filing_id, 'CURRENCY_REBASED',
    jsonb_build_object('from', v_old, 'to', v_res->>'currency', 'reason', btrim(_reason)));
  RETURN v_res || jsonb_build_object('previous_currency', v_old);
END $function$;

CREATE OR REPLACE FUNCTION public.returns_assign_filing(_filing_id uuid, _owner_user_id uuid, _team text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before jsonb; v_after jsonb;
BEGIN
  IF NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(),'returns_management','review')) THEN
    RAISE EXCEPTION 'Not authorised to assign return filings' USING ERRCODE = '42501';
  END IF;
  SELECT jsonb_build_object('assigned_reviewer_id', assigned_reviewer_id, 'assigned_team', assigned_team)
    INTO v_before FROM public.return_filings WHERE id = _filing_id;
  IF v_before IS NULL THEN RAISE EXCEPTION 'Filing not found'; END IF;
  IF NOT public.module_right_covers(auth.uid(), (SELECT f.entity_id FROM public.return_filings f WHERE f.id = _filing_id), ARRAY['returns_management']) THEN
    RAISE EXCEPTION 'This return is outside your regulatory scope' USING ERRCODE='42501';
  END IF;
  IF _owner_user_id IS NOT NULL AND NOT (public.is_internal_staff(_owner_user_id)
       AND public.module_entity_in_scope(_owner_user_id, (SELECT f.entity_id FROM public.return_filings f WHERE f.id = _filing_id), ARRAY['returns_management'])) THEN
    RAISE EXCEPTION 'The chosen officer is not responsible for this institution' USING ERRCODE='42501';
  END IF;

  UPDATE public.return_filings
     SET assigned_reviewer_id = _owner_user_id,
         assigned_team = _team,
         assigned_at = now(),
         assigned_by = auth.uid(),
         updated_at = now()
   WHERE id = _filing_id;

  v_after := jsonb_build_object('assigned_reviewer_id', _owner_user_id, 'assigned_team', _team);
  PERFORM public.log_compliance_audit('UPDATE'::compliance_audit_action, 'return_filing',
    _filing_id::text, v_before, v_after, 'Return filing ownership assignment');
  RETURN v_after;
END $function$;

CREATE OR REPLACE FUNCTION public.can_view_entity_returns(_user_id uuid, _licensee_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    public.is_super_admin(_user_id)
    OR (public.has_permission(_user_id, 'returns_management', 'view_all_entities') AND public.module_right_covers(_user_id,_licensee_id,ARRAY['returns_management']))
    OR public.user_has_entity_assignment(_user_id, _licensee_id,
         public.regulatory_function_for_module('returns_management'));
$function$;

CREATE OR REPLACE FUNCTION public.can_view_entity_returns(_user_id uuid, _licensee_id uuid, _workflow_status text, _status text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user_id IS NULL OR _licensee_id IS NULL THEN false
    WHEN public.is_super_admin(_user_id) THEN true
    WHEN (public.has_permission(_user_id, 'returns_management', 'view_all_entities') AND public.module_right_covers(_user_id,_licensee_id,ARRAY['returns_management'])) THEN true
    WHEN public.has_permission(_user_id, 'returns_management', 'view')
      AND public.user_has_entity_assignment(_user_id, _licensee_id,
            public.regulatory_function_for_module('returns_management')) THEN true
    WHEN public.user_has_entity_assignment(_user_id, _licensee_id,
            public.regulatory_function_for_module('returns_management'))
      AND public.is_assignment_only_regulator(_user_id)
      AND public.return_status_is_submitted_lifecycle(
        COALESCE(NULLIF(_workflow_status, ''), _status)
      ) THEN true
    ELSE false
  END;
$function$;

ALTER POLICY return_follows_institution ON public.returns_filed WITH CHECK (public.module_right_covers((SELECT auth.uid()), COALESCE(entity_id, on_behalf_of_licensee_id), ARRAY['returns_management']));