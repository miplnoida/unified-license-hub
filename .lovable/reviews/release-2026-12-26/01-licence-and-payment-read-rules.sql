-- DEF-E3-31, 34-38 and 77: licence matters were readable to anyone holding an older staff role,
-- whether or not they may view licences. The licence-view permission now decides; the regulator
-- and responsibility boundaries on every record are unchanged.
CREATE OR REPLACE FUNCTION public.license_staff_may_view(_uid uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT _uid IS NOT NULL
     AND (public.is_super_admin(_uid)
          OR (NOT public.has_external_role(_uid)
              AND public.is_internal_staff(_uid)
              AND public.has_permission(_uid, 'license_management', 'view')))
$$;
CREATE OR REPLACE FUNCTION public.license_config_staff_may_view(_uid uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT _uid IS NOT NULL
     AND (public.is_super_admin(_uid)
          OR (NOT public.has_external_role(_uid)
              AND public.is_internal_staff(_uid)
              AND public.has_any_permission(_uid, ARRAY['license_management.view','fee_management.view','application_management.view','settings.view'])))
$$;
REVOKE EXECUTE ON FUNCTION public.license_staff_may_view(uuid), public.license_config_staff_may_view(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.license_staff_may_view(uuid), public.license_config_staff_may_view(uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS "internal read license_variations" ON public.license_variations;
CREATE POLICY "internal read license_variations" ON public.license_variations FOR SELECT TO authenticated
  USING ((SELECT public.license_staff_may_view((SELECT auth.uid()))));
DROP POLICY IF EXISTS "internal read license_variation_items" ON public.license_variation_items;
CREATE POLICY "internal read license_variation_items" ON public.license_variation_items FOR SELECT TO authenticated
  USING ((SELECT public.license_staff_may_view((SELECT auth.uid()))));
DROP POLICY IF EXISTS "internal read license_decision_appeals" ON public.license_decision_appeals;
CREATE POLICY "internal read license_decision_appeals" ON public.license_decision_appeals FOR SELECT TO authenticated
  USING ((SELECT public.license_staff_may_view((SELECT auth.uid()))));
DROP POLICY IF EXISTS "internal read license_verification_cases" ON public.license_verification_cases;
CREATE POLICY "internal read license_verification_cases" ON public.license_verification_cases FOR SELECT TO authenticated
  USING ((SELECT public.license_staff_may_view((SELECT auth.uid()))));
DROP POLICY IF EXISTS "internal read license_verification_items" ON public.license_verification_items;
CREATE POLICY "internal read license_verification_items" ON public.license_verification_items FOR SELECT TO authenticated
  USING ((SELECT public.license_staff_may_view((SELECT auth.uid()))));
DROP POLICY IF EXISTS "fee process settings readable by internal staff" ON public.license_fee_process_settings;
CREATE POLICY "fee process settings readable by internal staff" ON public.license_fee_process_settings FOR SELECT TO authenticated
  USING ((SELECT public.license_config_staff_may_view((SELECT auth.uid()))));
DROP POLICY IF EXISTS "internal read license_fee_bindings" ON public.license_fee_bindings;
CREATE POLICY "internal read license_fee_bindings" ON public.license_fee_bindings FOR SELECT TO authenticated
  USING ((SELECT public.license_config_staff_may_view((SELECT auth.uid()))));
DROP POLICY IF EXISTS "internal read license_verification_templates" ON public.license_verification_templates;
CREATE POLICY "internal read license_verification_templates" ON public.license_verification_templates FOR SELECT TO authenticated
  USING ((SELECT public.license_config_staff_may_view((SELECT auth.uid()))));
DROP POLICY IF EXISTS "process templates readable by internal staff" ON public.process_templates;
CREATE POLICY "process templates readable by internal staff" ON public.process_templates FOR SELECT TO authenticated
  USING ((SELECT public.license_config_staff_may_view((SELECT auth.uid()))));
DROP POLICY IF EXISTS "internal read license_fee_assessments" ON public.license_fee_assessments;
CREATE POLICY "internal read license_fee_assessments" ON public.license_fee_assessments FOR SELECT TO authenticated
  USING ((SELECT public.license_config_staff_may_view((SELECT auth.uid()))));

CREATE OR REPLACE FUNCTION public.license_appealable_decisions(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'id', d.id, 'reference', d.decision_reference, 'decision_type', d.decision_type,
           'decision', d.decision, 'decided_at', d.decided_at, 'appeal_deadline', d.appeal_deadline)
         ORDER BY d.decided_at DESC), '[]'::jsonb)
    FROM public.license_decisions d
   WHERE d.license_id = _license_id
     AND COALESCE(d.appealable,false)
     AND (d.appeal_deadline IS NULL OR d.appeal_deadline >= current_date)
     AND NOT EXISTS (SELECT 1 FROM public.license_decision_appeals a
                      WHERE a.decision_id = d.id AND a.status NOT IN ('withdrawn','determined'))
     AND (NOT public.has_external_role(auth.uid())
          AND public.license_staff_may_view(auth.uid())
          AND public.can_read_license(auth.uid(), _license_id) AND public.license_case_in_scope(auth.uid(), _license_id));
$function$
;
CREATE OR REPLACE FUNCTION public.license_decision_appeal_view(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'appeal', to_jsonb(ap),
           'decision', jsonb_build_object('id', d.id, 'reference', d.decision_reference,
             'decision_type', d.decision_type, 'decision', d.decision, 'decided_at', d.decided_at,
             'effective_date', d.effective_date, 'appeal_deadline', d.appeal_deadline,
             'appealable', d.appealable, 'rationale', d.rationale)
         ) ORDER BY ap.lodged_at DESC), '[]'::jsonb)
    FROM public.license_decision_appeals ap
    JOIN public.license_decisions d ON d.id = ap.decision_id
   WHERE ap.license_id = _license_id AND (NOT public.has_external_role(auth.uid())
          AND public.license_staff_may_view(auth.uid())
          AND public.can_read_license(auth.uid(), _license_id) AND public.license_case_in_scope(auth.uid(), _license_id));
$function$
;
CREATE OR REPLACE FUNCTION public.license_fee_ledger(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'assessments', COALESCE((SELECT jsonb_agg(to_jsonb(a) ORDER BY a.assessed_at DESC)
                               FROM public.license_fee_assessments a WHERE a.license_id = _license_id), '[]'::jsonb),
    'summary', COALESCE((SELECT jsonb_build_object(
                    'outstanding', count(*) FILTER (WHERE status IN ('due','paid')),
                    'outstanding_amount', COALESCE(sum(amount) FILTER (WHERE status IN ('due','paid')), 0),
                    'verified', count(*) FILTER (WHERE status='verified'),
                    'waived', count(*) FILTER (WHERE status='waived'))
                  FROM public.license_fee_assessments WHERE license_id = _license_id),
                 jsonb_build_object('outstanding',0,'outstanding_amount',0,'verified',0,'waived',0)),
    'gates', public.license_lifecycle_gates(_license_id, NULL)
  ) WHERE public.license_staff_may_view(auth.uid()) AND public.license_case_in_scope(auth.uid(),_license_id);
$function$
;
CREATE OR REPLACE FUNCTION public.license_related_cases(_license_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid(); l record;
BEGIN
  PERFORM public.license_scope_require(_license_id);
  IF uid IS NULL OR NOT public.license_staff_may_view(uid) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
  SELECT * INTO l FROM public.licenses WHERE id = _license_id;
  IF l IS NULL THEN RAISE EXCEPTION 'LICENSE_NOT_FOUND' USING ERRCODE='22023'; END IF;

  RETURN jsonb_build_object(
    'originating_application', (
      SELECT jsonb_build_object('id', a.id, 'status', a.status, 'created_at', a.created_at,
                                'href', '/applications/' || a.id)
        FROM public.applications a WHERE a.id = l.application_id AND public.application_within_responsibility(uid,a.id)),
    'lifecycle_matters', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'matter_kind', m.matter_kind,
              'stage', m.stage, 'status', m.status, 'source_kind', m.source_kind,
              'created_at', m.created_at) ORDER BY m.created_at DESC), '[]'::jsonb)
        FROM public.license_lifecycle_matters m WHERE m.license_id = l.id),
    'conditions', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'status', c.status,
              'description', LEFT(COALESCE(c.description,''), 160)) ORDER BY c.created_at DESC), '[]'::jsonb)
        FROM public.license_conditions c WHERE c.license_id = l.id),
    'fp_roles', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', r.id, 'person_id', r.individual_id,
              'href', '/fpa/individuals/' || r.individual_id) ORDER BY r.created_at DESC), '[]'::jsonb)
        FROM public.fp_individual_roles r WHERE r.license_id = l.id),
    'fp_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', ap.id, 'status', ap.status) ORDER BY ap.created_at DESC), '[]'::jsonb)
        FROM public.fp_appeals ap WHERE ap.license_id = l.id),
    'supervisory_plans', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', sp.id, 'status', sp.status) ORDER BY sp.created_at DESC), '[]'::jsonb)
        FROM public.supervisory_plans sp WHERE sp.license_id = l.id),
    'enforcement', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'case_number', e.case_number,
              'status', e.status, 'href', '/enforcement/' || e.id) ORDER BY e.created_at DESC), '[]'::jsonb)
        FROM public.enforcement_actions e
       WHERE e.source_type = 'license' AND e.source_id = l.id),
    'decision_appeals', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', da.id, 'status', da.status) ORDER BY da.created_at DESC), '[]'::jsonb)
        FROM public.license_decision_appeals da
        JOIN public.license_decisions d ON d.id = da.decision_id
       WHERE d.license_id = l.id),
    'correspondence', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', t.id, 'subject', t.subject,
              'status', t.status, 'thread_type', t.thread_type, 'created_at', t.created_at,
              'href', '/correspondence/' || t.id) ORDER BY t.created_at DESC), '[]'::jsonb)
        FROM public.correspondence_threads t
       WHERE t.source_type = 'license' AND t.source_id = l.id));
END $function$
;
CREATE OR REPLACE FUNCTION public.license_variation_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'variation', to_jsonb(v),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_variation_items i WHERE i.variation_id = v.id), '[]'::jsonb)
         ) ORDER BY v.requested_at DESC), '[]'::jsonb)
    FROM public.license_variations v
   WHERE v.license_id = _license_id
     AND (NOT public.has_external_role(auth.uid())
          AND public.license_staff_may_view(auth.uid())
          AND public.can_read_license(auth.uid(), _license_id) AND public.license_case_in_scope(auth.uid(), _license_id));
$function$
;
CREATE OR REPLACE FUNCTION public.license_verification_case_view(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'case', to_jsonb(c),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_verification_items i WHERE i.case_id = c.id), '[]'::jsonb)
         ) ORDER BY c.started_at DESC), '[]'::jsonb)
    FROM public.license_verification_cases c
   WHERE c.license_id = _license_id AND public.license_staff_may_view(auth.uid()) AND public.license_case_in_scope(auth.uid(),_license_id);
$function$
;

CREATE OR REPLACE FUNCTION public.license_fee_configuration_overview()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE uid uuid := auth.uid();
BEGIN
  IF uid IS NULL OR NOT public.license_config_staff_may_view(uid) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;
  RETURN jsonb_build_object(
    'fee_types', (SELECT COALESCE(jsonb_agg(jsonb_build_object('code', ft.code, 'name', ft.name, 'status', ft.status)
                                            ORDER BY ft.code), '[]'::jsonb) FROM public.fee_types ft),
    'bindings', (SELECT COALESCE(jsonb_agg(to_jsonb(b) ORDER BY b.purpose, b.matter_kind, b.fee_type_code), '[]'::jsonb)
                   FROM public.license_fee_bindings b),
    'schedules', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', fc.id, 'name', fc.name, 'fee_type', fc.fee_type,
                                                              'amount', fc.amount, 'currency', fc.currency,
                                                              'is_active', fc.is_active) ORDER BY fc.name), '[]'::jsonb)
                    FROM public.fee_configurations fc),
    'process_settings', (SELECT COALESCE(jsonb_agg(to_jsonb(s) ORDER BY s.matter_kind), '[]'::jsonb)
                           FROM public.license_fee_process_settings s),
    'verification_templates', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                                  'id', t.id, 'template_key', t.template_key, 'version', t.version,
                                  'name', t.name, 'matter_kind', t.matter_kind, 'purpose', t.purpose,
                                  'is_active', t.is_active, 'effective_from', t.effective_from,
                                  'effective_to', t.effective_to,
                                  'total_items', jsonb_array_length(t.items),
                                  'mandatory_items', (SELECT count(*) FROM jsonb_array_elements(t.items) i
                                                       WHERE COALESCE((i->>'required')::boolean,true)),
                                  'blocking_semantics', t.blocking_semantics)
                                  ORDER BY t.matter_kind, t.template_key, t.version), '[]'::jsonb)
                                FROM public.license_verification_templates t),
    'process_templates', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
                              'id', p.id, 'template_key', p.template_key, 'version', p.version, 'name', p.name,
                              'process_code', p.process_code, 'purpose', p.purpose, 'is_active', p.is_active,
                              'step_count', jsonb_array_length(p.steps)) ORDER BY p.process_code, p.version), '[]'::jsonb)
                            FROM public.process_templates p));
END $function$
;
CREATE OR REPLACE FUNCTION public.license_fee_simulate(_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_matter text := COALESCE(_payload->>'matter_kind','renewal');
  v_action text := NULLIF(_payload->>'action_key','');
  v_reg uuid := NULLIF(_payload->>'regulator_id','')::uuid;
  v_sec uuid := NULLIF(_payload->>'sector_id','')::uuid;
  v_sub uuid := NULLIF(_payload->>'sub_sector_id','')::uuid;
  v_cat uuid := NULLIF(_payload->>'category_id','')::uuid;
  v_type text := NULLIF(_payload->>'license_type','');
  v_purpose text := COALESCE(NULLIF(_payload->>'purpose',''),'PRODUCTION');
  v_qty numeric := COALESCE((_payload->>'quantity')::numeric, 1);
  v_enabled boolean; out jsonb := '[]'::jsonb; b record; v_matched jsonb := '[]'::jsonb;
BEGIN
  IF uid IS NULL OR NOT public.license_config_staff_may_view(uid) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  SELECT s.fees_enabled INTO v_enabled
    FROM public.license_fee_process_settings s
   WHERE s.matter_kind = v_matter
     AND (s.regulator_id IS NULL OR s.regulator_id = v_reg)
   ORDER BY (s.regulator_id IS NOT NULL) DESC LIMIT 1;

  FOR b IN
    SELECT fb.*, fc.amount AS schedule_amount, fc.currency AS schedule_currency, fc.name AS schedule_name,
           fc.is_active AS schedule_active,
           (CASE WHEN fb.category_id  IS NOT NULL THEN 8 ELSE 0 END
          + CASE WHEN fb.sub_sector_id IS NOT NULL THEN 4 ELSE 0 END
          + CASE WHEN fb.sector_id    IS NOT NULL THEN 2 ELSE 0 END
          + CASE WHEN fb.action_key   IS NOT NULL THEN 1 ELSE 0 END) AS specificity
      FROM public.license_fee_bindings fb
      LEFT JOIN public.fee_configurations fc ON fc.id = fb.fee_configuration_id
     WHERE fb.matter_kind = v_matter
       AND fb.purpose = v_purpose
       AND (fb.action_key IS NULL OR v_action IS NULL OR fb.action_key = v_action)
       AND (fb.regulator_id  IS NULL OR v_reg  IS NULL OR fb.regulator_id  = v_reg)
       AND (fb.sector_id     IS NULL OR v_sec  IS NULL OR fb.sector_id     = v_sec)
       AND (fb.sub_sector_id IS NULL OR v_sub  IS NULL OR fb.sub_sector_id = v_sub)
       AND (fb.category_id   IS NULL OR v_cat  IS NULL OR fb.category_id   = v_cat)
       AND (fb.license_type  IS NULL OR v_type IS NULL OR fb.license_type  = v_type)
     ORDER BY specificity DESC, fb.created_at
  LOOP
    DECLARE
      v_amount numeric := COALESCE(b.amount_override, b.schedule_amount, 0);
      v_effective boolean := b.effective_from <= current_date
                         AND (b.effective_to IS NULL OR b.effective_to >= current_date);
      v_dup boolean := EXISTS (SELECT 1 FROM jsonb_array_elements(v_matched) x
                                WHERE x->>'c' = COALESCE(b.fee_type_code,''));
      v_would boolean;
      v_reason text;
    BEGIN
      v_would := b.is_active AND v_effective AND NOT v_dup
                 AND COALESCE(v_enabled, true) AND b.purpose <> 'TEMPLATE';
      v_reason := CASE
        WHEN b.purpose = 'TEMPLATE' THEN 'Configuration template — never resolves at runtime'
        WHEN NOT b.is_active THEN 'Workflow fee binding disabled'
        WHEN NOT v_effective THEN 'Outside effective dates'
        WHEN COALESCE(v_enabled, true) = false THEN 'Fees disabled for this regulator/process'
        WHEN v_dup THEN 'Superseded by a more specific binding for the same fee type'
        ELSE 'Most specific active binding for this fee type at this scope' END;
      IF v_would THEN v_matched := v_matched || jsonb_build_array(jsonb_build_object('c', COALESCE(b.fee_type_code,''))); END IF;

      out := out || jsonb_build_array(jsonb_build_object(
        'binding_id', b.id, 'binding_key', b.binding_key, 'purpose', b.purpose,
        'fee_type_code', b.fee_type_code, 'description', b.description,
        'schedule_name', b.schedule_name, 'schedule_active', b.schedule_active,
        'catalogue_state', CASE WHEN EXISTS (SELECT 1 FROM public.fee_types ft
                                              WHERE upper(COALESCE(ft.code,'')) = b.fee_type_code
                                                AND ft.status = 'active')
                                THEN 'AVAILABLE' ELSE 'NOT_IN_CATALOGUE' END,
        'binding_enabled', b.is_active,
        'unit_amount', v_amount, 'quantity', v_qty,
        'total', ROUND(v_amount * v_qty, 2),
        'currency', COALESCE(b.currency, b.schedule_currency, public.monetary_base_currency()),
        'charge_basis', b.charge_basis,
        'trigger_event', b.trigger_event, 'trigger_timing', b.trigger_timing,
        'workflow_step_key', b.workflow_step_key,
        'gate_policy', b.gate_policy,
        'payment_verification_required', b.payment_verification_required,
        'effective_from', b.effective_from, 'effective_to', b.effective_to,
        'specificity', b.specificity,
        'would_assess', v_would, 'reason', v_reason));
    END;
  END LOOP;

  RETURN jsonb_build_object(
    'simulated_at', now(),
    'creates_obligation', false,
    'matter_kind', v_matter,
    'process_fees_enabled', COALESCE(v_enabled, true),
    'process_fees_setting_present', v_enabled IS NOT NULL,
    'candidates', out);
END $function$
;
CREATE OR REPLACE FUNCTION public.process_preview(_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  uid uuid := auth.uid();
  v_code text := COALESCE(_payload->>'process_code','LICENCE_RENEWAL');
  v_matter text := COALESCE(_payload->>'matter_kind', CASE v_code
                     WHEN 'LICENCE_RENEWAL' THEN 'renewal'
                     WHEN 'LICENCE_APPLICATION' THEN 'application'
                     ELSE 'registration' END);
  tpl record; v_fees jsonb; v_steps jsonb := '[]'::jsonb; s jsonb; v_tplv record;
BEGIN
  IF uid IS NULL OR NOT public.license_config_staff_may_view(uid) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE='42501'; END IF;

  SELECT * INTO tpl FROM public.process_templates
   WHERE process_code = v_code
     AND (regulator_id IS NULL OR regulator_id = NULLIF(_payload->>'regulator_id','')::uuid)
     AND (sector_id    IS NULL OR sector_id    = NULLIF(_payload->>'sector_id','')::uuid)
     AND (license_type IS NULL OR license_type = NULLIF(_payload->>'license_type',''))
     AND effective_from <= current_date
     AND (effective_to IS NULL OR effective_to >= current_date)
   ORDER BY is_active DESC,
            (CASE WHEN license_type IS NOT NULL THEN 4 ELSE 0 END
           + CASE WHEN sector_id    IS NOT NULL THEN 2 ELSE 0 END
           + CASE WHEN regulator_id IS NOT NULL THEN 1 ELSE 0 END) DESC,
            version DESC
   LIMIT 1;
  IF tpl IS NULL THEN
    RETURN jsonb_build_object('resolved', false, 'reason', 'No process template configured for this selection.');
  END IF;

  v_fees := (public.license_fee_simulate(_payload || jsonb_build_object('matter_kind', v_matter)))->'candidates';

  SELECT * INTO v_tplv FROM public.license_verification_templates t
   WHERE t.matter_kind = v_matter
     AND t.superseded_by IS NULL
     AND (t.license_type IS NULL OR t.license_type = NULLIF(_payload->>'license_type',''))
     AND (t.sector_id    IS NULL OR t.sector_id    = NULLIF(_payload->>'sector_id','')::uuid)
     AND (t.regulator_id IS NULL OR t.regulator_id = NULLIF(_payload->>'regulator_id','')::uuid)
   ORDER BY t.is_active DESC, t.version DESC LIMIT 1;

  FOR s IN SELECT value FROM jsonb_array_elements(tpl.steps) LOOP
    DECLARE
      v_code2 text := s->>'key';
      v_fee jsonb := (SELECT x FROM jsonb_array_elements(COALESCE(v_fees,'[]'::jsonb)) x
                       WHERE x->>'workflow_step_key' = v_code2 LIMIT 1);
    BEGIN
      v_steps := v_steps || jsonb_build_array(s || jsonb_build_object(
        'resolved_fee', v_fee,
        'fee_state', CASE
           WHEN v_fee IS NULL AND (s->'fee') IS NULL THEN 'not_applicable'
           WHEN v_fee IS NULL THEN 'not_configured'
           WHEN (v_fee->>'would_assess')::boolean THEN 'enabled'
           ELSE 'disabled' END,
        'resolved_verification', CASE WHEN COALESCE((s->>'verification')::boolean,false) AND v_tplv.id IS NOT NULL
           THEN jsonb_build_object('template_key', v_tplv.template_key, 'version', v_tplv.version,
                                   'active', v_tplv.is_active, 'purpose', v_tplv.purpose,
                                   'mandatory_items', (SELECT count(*) FROM jsonb_array_elements(v_tplv.items) i
                                                        WHERE COALESCE((i->>'required')::boolean,true)),
                                   'total_items', jsonb_array_length(v_tplv.items))
           ELSE NULL END));
    END;
  END LOOP;

  RETURN jsonb_build_object(
    'resolved', true,
    'process_code', tpl.process_code,
    'template_key', tpl.template_key,
    'template_version', tpl.version,
    'template_name', tpl.name,
    'template_active', tpl.is_active,
    'purpose', tpl.purpose,
    'matter_kind', v_matter,
    'steps', v_steps);
END $function$
;

-- Payment evidence and remarks follow the right to the payment itself. Removing another person's
-- evidence is a finance action.
DROP POLICY IF EXISTS "An uploader or the regulator may remove an attachment" ON public.payment_attachments;
CREATE POLICY "An uploader or the regulator may remove an attachment" ON public.payment_attachments FOR DELETE TO authenticated
  USING (uploaded_by = (SELECT auth.uid())
         OR (public.fee_can_view_payment((SELECT auth.uid()), payment_id)
             AND (SELECT public.is_internal_staff((SELECT auth.uid())))
             AND (SELECT public.has_any_permission((SELECT auth.uid()), ARRAY['fee_management.edit','fee_management.verify_payment']))));
DROP POLICY IF EXISTS "Internal staff can insert remarks" ON public.payment_remarks;
CREATE POLICY "Internal staff can insert remarks" ON public.payment_remarks FOR INSERT TO authenticated
  WITH CHECK (author_id = (SELECT auth.uid())
              AND (SELECT public.is_internal_staff((SELECT auth.uid())))
              AND public.fee_can_view_payment((SELECT auth.uid()), payment_id));
DROP POLICY IF EXISTS fee_payment_references_read ON public.fee_payment_references;
CREATE POLICY fee_payment_references_read ON public.fee_payment_references FOR SELECT TO authenticated
  USING ((SELECT public.is_internal_staff((SELECT auth.uid()))) AND public.fee_can_view_payment((SELECT auth.uid()), payment_id));

-- Internal guard routines are run by the database itself, never by a signed-out visitor.
REVOKE EXECUTE ON FUNCTION public.examination_child_write_allowed(uuid,uuid), public.examination_is_prudential(uuid),
  public.examination_lead_eligible(uuid,uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.examination_creation_guard(), public.examination_data_request_delete_guard(),
  public.examination_exit_meeting_guard(), public.examination_scoping_guard(), public.examination_team_conflict_guard(),
  public.supervisory_finding_owner_guard(), public.thematic_review_closed_guard(), public.thematic_review_scope_guard()
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.examination_child_write_allowed(uuid,uuid), public.examination_is_prudential(uuid),
  public.examination_lead_eligible(uuid,uuid) TO authenticated, service_role;

-- Pictures stay viewable by their address; listing every file no longer is.
DROP POLICY IF EXISTS "Anyone can read branding assets" ON storage.objects;
CREATE POLICY "Settings staff can list branding assets" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'branding-assets' AND ((SELECT public.is_super_admin((SELECT auth.uid()))) OR (SELECT public.has_permission((SELECT auth.uid()), 'settings', 'edit'))));
DROP POLICY IF EXISTS "Avatars are publicly readable" ON storage.objects;
CREATE POLICY "People can list their own avatar files" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'avatars' AND ((SELECT public.is_super_admin((SELECT auth.uid()))) OR (SELECT auth.uid())::text = (storage.foldername(name))[1]));
