CREATE OR REPLACE FUNCTION public.prudential_visible_entities(_user uuid)
 RETURNS TABLE(id uuid, name text, sector_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH flags AS (
    SELECT
      _user IS NOT NULL AND NOT public.has_external_role(_user) AS internal,
      _user IS NOT NULL AND (
        public.is_super_admin(_user)
        OR public.has_permission(_user, 'prudential_supervision', 'view_all_entities')
      ) AS view_all,
      _user IS NOT NULL AND public.has_permission(_user, 'prudential_supervision', 'view') AS can_view
  )
  SELECT l.id, l.name, l.sector_id
    FROM public.licensees l, flags f
   WHERE f.internal
     AND (
       f.view_all
       OR (
         f.can_view
         AND (
           l.lead_regulator_id = _user
           OR l.regulator_officer_id = _user
           OR l.alternate_regulator_id = _user
           OR EXISTS (SELECT 1 FROM public.entity_user_access eua
                       WHERE (eua.entity_id = l.id AND eua.user_id = _user) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date))
         )
       )
     );
$function$;

CREATE OR REPLACE FUNCTION public.sec_user_memberships(_user_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'entity_id', m.entity_id,
    'entity_name', l.name,
    'membership_role', r.key,
    'membership_role_label', r.label,
    'is_primary_rep', r.is_primary_representative,
    'effective_from', m.effective_from,
    'capabilities', COALESCE((
      SELECT jsonb_agg(p.capability ORDER BY p.capability)
      FROM public.entity_membership_role_permissions p
      WHERE p.membership_role_id = r.id
    ), '[]'::jsonb)
  ) ORDER BY l.name), '[]'::jsonb)
  FROM public.entity_user_memberships m
  JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
  JOIN public.licensees l ON l.id = m.entity_id
  WHERE (m.user_id = _user_id
    AND m.status = 'APPROVED'
    AND (m.effective_from IS NULL OR m.effective_from <= now())
    AND (m.effective_to IS NULL OR m.effective_to > now())) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to);
$function$;

CREATE OR REPLACE FUNCTION public.set_application_establishment_target(_application_id uuid, _establishment_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_app public.applications;
  v_est public.regulated_establishments;
  v_lic public.licenses;
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_app FROM public.applications WHERE id = _application_id;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND' USING ERRCODE = '22023';
  END IF;
  IF NOT (v_app.applicant_id = v_uid
          OR EXISTS (SELECT 1 FROM public.entity_user_memberships m
                      WHERE (m.entity_id = v_app.entity_id AND m.user_id = v_uid AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))
          OR public.has_permission(v_uid,'license_management','edit')) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_lic FROM public.licenses WHERE id = NULLIF(v_app.data->>'license_id','')::uuid;
  IF v_lic.id IS NULL THEN
    RAISE EXCEPTION 'LICENSE_CONTEXT_REQUIRED' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_est FROM public.regulated_establishments WHERE id = _establishment_id;
  IF v_est.id IS NULL OR v_est.entity_id IS DISTINCT FROM v_lic.holder_id THEN
    RAISE EXCEPTION 'ESTABLISHMENT_NOT_APPLICABLE' USING ERRCODE = '22023';
  END IF;
  IF v_est.license_id IS NOT NULL AND v_est.license_id <> v_lic.id THEN
    RAISE EXCEPTION 'ESTABLISHMENT_NOT_APPLICABLE' USING ERRCODE = '22023';
  END IF;
  IF v_est.status <> 'ACTIVE' THEN
    RAISE EXCEPTION 'ESTABLISHMENT_ALREADY_CLOSED' USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.establishment_context_writer','on', true);
  UPDATE public.applications
     SET data = jsonb_set(COALESCE(data,'{}'::jsonb), '{protected_establishment}',
                jsonb_build_object('establishment_id', v_est.id,
                                   'establishment_reference', v_est.establishment_reference,
                                   'set_by', v_uid, 'set_at', now()), true)
   WHERE id = _application_id;
  PERFORM set_config('app.establishment_context_writer','', true);

  RETURN jsonb_build_object('success', true, 'establishment_id', v_est.id,
                            'establishment_reference', v_est.establishment_reference);
END $function$;

CREATE OR REPLACE FUNCTION public.wb_entity_member(_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
     WHERE (m.entity_id = _entity_id AND m.user_id = auth.uid()
       AND upper(COALESCE(m.status,'')) = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
  );
$function$;

CREATE OR REPLACE FUNCTION public.wb_membership_capability(_entity_id uuid, _capability text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.entity_user_memberships m
      JOIN public.entity_membership_role_permissions c ON c.membership_role_id = m.membership_role_id
     WHERE (m.entity_id = _entity_id AND m.user_id = auth.uid()
       AND upper(COALESCE(m.status,'')) = 'APPROVED'
       AND c.capability = _capability) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to));
$function$;

CREATE OR REPLACE FUNCTION public.withdraw_application(_application_id uuid, _reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_is_owner boolean := false;
  v_is_staff boolean := false;
  v_now timestamptz := now();
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','UNAUTHORIZED','code','UNAUTHORIZED','http',401);
  END IF;
  IF _reason IS NULL OR length(trim(_reason)) < 5 THEN
    RETURN jsonb_build_object('error','A withdrawal reason is required','code','REASON_REQUIRED','http',422);
  END IF;

  SELECT * INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  v_is_staff := public.is_super_admin(v_uid)
                OR public.has_permission(v_uid, 'application_management', 'edit');

  v_is_owner := v_app.applicant_id = v_uid
                OR (v_app.entity_id IS NOT NULL AND EXISTS (
                      SELECT 1 FROM public.entity_user_memberships m
                       WHERE (m.entity_id = v_app.entity_id AND m.user_id = v_uid AND m.status = 'APPROVED') AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)));

  IF NOT (v_is_owner OR v_is_staff) THEN
    RETURN jsonb_build_object('error','You cannot withdraw this application','code','FORBIDDEN','http',403);
  END IF;

  IF v_app.status = 'withdrawn' THEN
    RETURN jsonb_build_object('success',true,'http',200,'already_processed',true,'application_id',_application_id);
  END IF;

  IF v_app.status IN ('approved','rejected','cancelled') THEN
    RETURN jsonb_build_object('error',format('Cannot withdraw an application in ''%s'' status', v_app.status),
                              'code','INVALID_STATUS','http',409);
  END IF;

  PERFORM set_config('app.workflow_mutation_context', 'trusted', true);

  UPDATE public.applications
     SET status = 'withdrawn', updated_at = v_now,
         data = COALESCE(data,'{}'::jsonb) || jsonb_build_object(
                  'withdrawn_at', v_now, 'withdrawn_by', v_uid, 'withdrawal_reason', trim(_reason))
   WHERE id = _application_id;

  UPDATE public.workflow_instances
     SET status = 'cancelled', completed_at = v_now, updated_at = v_now
   WHERE entity_id = _application_id AND entity_type = 'application' AND status = 'active';

  INSERT INTO public.approval_actions (application_id, actor_id, action, action_type, comments, responded_at)
  VALUES (_application_id, v_uid, 'withdraw', 'withdraw', trim(_reason), v_now);

  PERFORM public.create_audit_log(v_uid, 'application_withdrawn', 'application', _application_id::text, NULL,
    jsonb_build_object('reason', trim(_reason), 'previous_status', v_app.status,
                       'by_staff', v_is_staff), NULL);

  PERFORM public.create_notification(v_app.applicant_id,
    'Application Withdrawn: ' || COALESCE(v_app.application_number, ''),
    'This application has been withdrawn. Reason: ' || trim(_reason),
    'warning', 'application', _application_id::text);

  RETURN jsonb_build_object('success',true,'http',200,'application_id',_application_id,'status','withdrawn');
END $function$;

ALTER POLICY "par_read" ON public.prudential_action_responses USING ((EXISTS ( SELECT 1
   FROM prudential_actions a
  WHERE ((a.id = prudential_action_responses.action_id) AND (can_read_prudential_entity(auth.uid(), a.entity_id) OR (a.entity_owner_user_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_access eua
          WHERE ((eua.entity_id = a.entity_id) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)))) OR (EXISTS ( SELECT 1
           FROM profiles p
          WHERE ((p.id = auth.uid()) AND (p.licensee_id = a.entity_id)))))))));

ALTER POLICY "pae_read" ON public.prudential_action_events USING ((EXISTS ( SELECT 1
   FROM prudential_actions a
  WHERE ((a.id = prudential_action_events.action_id) AND (can_read_prudential_entity(auth.uid(), a.entity_id) OR (a.entity_owner_user_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_access eua
          WHERE ((eua.entity_id = a.entity_id) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)))) OR (EXISTS ( SELECT 1
           FROM profiles p
          WHERE ((p.id = auth.uid()) AND (p.licensee_id = a.entity_id)))))))));

ALTER POLICY "supervisory plans entity read" ON public.legacy_supervisory_plans USING ((EXISTS ( SELECT 1
   FROM entity_user_access eua
  WHERE ((eua.entity_id = legacy_supervisory_plans.entity_id) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)))));

ALTER POLICY "supervisory actions entity read" ON public.legacy_supervisory_plan_actions USING ((EXISTS ( SELECT 1
   FROM (legacy_supervisory_plans p
     JOIN entity_user_access eua ON ((eua.entity_id = p.entity_id)))
  WHERE ((p.id = legacy_supervisory_plan_actions.plan_id) AND (eua.user_id = auth.uid()) AND public.entity_link_current(eua.is_active, eua.start_date, eua.end_date)))));

ALTER POLICY "acknowledgements readable by staff and the filing entity" ON public.post_license_acknowledgements USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = post_license_acknowledgements.application_id) AND ((a.applicant_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = a.entity_id) AND (m.user_id = auth.uid()) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))))))))));

ALTER POLICY "effect ledger readable by staff and the filing entity" ON public.post_license_effects USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM applications a
  WHERE ((a.id = post_license_effects.application_id) AND ((a.applicant_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = a.entity_id) AND (m.user_id = auth.uid()) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))))))))));

ALTER POLICY "establishments readable by staff and owning entity" ON public.regulated_establishments USING ((has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
   FROM entity_user_memberships m
  WHERE ((m.entity_id = regulated_establishments.entity_id) AND (m.user_id = auth.uid()) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to))))));

ALTER POLICY "establishment events readable by staff and owning entity" ON public.regulated_establishment_events USING ((EXISTS ( SELECT 1
   FROM regulated_establishments e
  WHERE ((e.id = regulated_establishment_events.establishment_id) AND (has_permission(auth.uid(), 'license_management'::text, 'view'::text) OR (EXISTS ( SELECT 1
           FROM entity_user_memberships m
          WHERE ((m.entity_id = e.entity_id) AND (m.user_id = auth.uid()) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)))))))));