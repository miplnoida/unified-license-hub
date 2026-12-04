-- 0071 Licensing lifecycle: server-authoritative form requirements, RFI response
-- rights, one editability rule, duplicate-submission guard, dormant payment rules.

CREATE OR REPLACE FUNCTION public.application_applicant_can_edit(_application_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT COALESCE((
    SELECT CASE
      WHEN lower(COALESCE(a.status,'draft')) IN ('draft','in_progress','pending_payment')
        THEN a.submitted_at IS NULL
      WHEN lower(a.status) IN ('info_requested','query_raised','returned','returned_for_correction',
                               'resubmission_requested','resubmission_required')
        THEN true
      ELSE false
    END
    FROM public.applications a WHERE a.id = _application_id), false)
$fn$;
REVOKE ALL ON FUNCTION public.application_applicant_can_edit(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_applicant_can_edit(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.application_can_respond_rfi(_user uuid, _application_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
  SELECT _user IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.applications a
     WHERE a.id = _application_id
       AND (a.applicant_id = _user
            OR public.external_can_access_application(_user, a.id, 'can_respond_rfi'::text)))
$fn$;
REVOKE ALL ON FUNCTION public.application_can_respond_rfi(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.application_can_respond_rfi(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.can_mutate_application(_user uuid, _application_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT CASE
    WHEN _user IS NULL OR _application_id IS NULL THEN false
    WHEN public.is_super_admin(_user) THEN true
    WHEN public.has_permission(_user, 'application_management','edit') THEN true
    WHEN public.has_permission(_user, 'application_management','workflow_action') THEN true
    ELSE EXISTS (
      SELECT 1 FROM public.applications a
       WHERE a.id = _application_id
         -- Applicant side: only while unsubmitted or a correction is outstanding.
         AND public.application_applicant_can_edit(a.id)
         AND (
           a.applicant_id = _user
           OR public.external_can_access_application(_user, a.id, 'can_submit'::text)
           OR public.external_can_access_application(_user, a.id, 'can_respond_rfi'::text)
         )
    )
  END
$function$;

-- Targeted edits to existing routines. Each edit must match exactly once in the
-- live definition, otherwise the whole migration stops. The fully expanded result
-- is kept in .lovable/reviews/licensing-fix/0071_licensing_lifecycle.expanded.sql
DO $patch$
DECLARE
  v_patches jsonb := jsonb_build_array(
    jsonb_build_object('fn', 'application_classification_update', 'a', $p$  v_editable := coalesce(lower(v_app.status),'draft')
                in ('draft','in_progress','resubmission_requested','query_raised');$p$, 'b', $p$  -- One server rule for every caller: unsubmitted, or a correction is outstanding.
  v_editable := public.application_applicant_can_edit(_application_id);$p$),
    jsonb_build_object('fn', 'application_classification_update', 'a', $p$  v_pruned int := 0;
$p$, 'b', $p$  v_pruned int := 0;
  v_reg uuid;
$p$),
    jsonb_build_object('fn', 'application_classification_update', 'a', $p$  v_set := public.application_resolve_form_set(
             v_app.regulator_id, _sector_id,$p$, 'b', $p$  -- Forms belong to the regulator that owns the selected sector/category
  -- (same rule as submission), not to whatever regulator the draft started under.
  v_reg := public._resolve_effective_regulator(v_app.regulator_id, _sector_id, _category_id);

  v_set := public.application_resolve_form_set(
             v_reg, _sector_id,$p$),
    jsonb_build_object('fn', 'application_classification_update', 'a', $p$         license_type = coalesce(nullif(_license_type,''), license_type),
         updated_at = now()$p$, 'b', $p$         license_type = coalesce(nullif(_license_type,''), license_type),
         regulator_id = coalesce(v_reg, regulator_id),
         updated_at = now()$p$),
    jsonb_build_object('fn', 'application_draft_save', 'a', $p$  IF COALESCE(v_app.status, 'draft') NOT IN (
    'draft', 'in_progress', 'returned', 'returned_for_correction', 'info_requested', 'query_raised',
    'resubmission_required', 'resubmission_requested', 'pending_payment'
  ) AND NOT public.is_super_admin(v_uid)
    AND NOT public.has_permission(v_uid, 'application_management', 'edit') THEN
    RAISE EXCEPTION 'APPLICATION_NOT_EDITABLE: This application is not currently open for editing.'
      USING ERRCODE = '42501';
  END IF;

  IF v_app.status IN ('in_progress','submitted') AND v_app.submitted_at IS NOT NULL
     AND NOT public.is_super_admin(v_uid)
     AND NOT public.has_permission(v_uid, 'application_management', 'edit') THEN
    RAISE EXCEPTION 'APPLICATION_UNDER_REVIEW: This application is under regulator review and cannot be edited.'
      USING ERRCODE = '42501';
  END IF;

$p$, 'b', $p$  IF NOT public.is_super_admin(v_uid)
     AND NOT public.has_permission(v_uid, 'application_management', 'edit')
     AND NOT public.application_applicant_can_edit(_application_id) THEN
    IF v_app.status IN ('in_progress','submitted') AND v_app.submitted_at IS NOT NULL THEN
      RAISE EXCEPTION 'APPLICATION_UNDER_REVIEW: This application is under regulator review and cannot be edited.'
        USING ERRCODE = '42501';
    END IF;
    RAISE EXCEPTION 'APPLICATION_NOT_EDITABLE: This application is not currently open for editing.'
      USING ERRCODE = '42501';
  END IF;

  -- Server-owned keys survive a browser save: the pinned form list (initial
  -- licensing only, once the server has resolved it) and the pre-RFI status.
  IF _data IS NOT NULL AND v_app.data IS NOT NULL THEN
    IF v_app.data ? 'pre_rfi_status' THEN
      _data := _data || jsonb_build_object('pre_rfi_status', v_app.data->'pre_rfi_status');
    END IF;
    IF v_app.data ? 'form_applicability' AND v_app.data ? 'form_template_ids'
       AND NULLIF(v_app.data->>'service_id','') IS NULL
       AND NULLIF(v_app.data->>'license_id','') IS NULL THEN
      _data := _data || jsonb_build_object(
        'form_template_ids', v_app.data->'form_template_ids',
        'form_applicability', v_app.data->'form_applicability');
    END IF;
  END IF;

$p$),
    jsonb_build_object('fn', 'submit_application', 'a', $p$         regulator_id, data
    INTO v_app$p$, 'b', $p$         regulator_id, data, submitted_at
    INTO v_app$p$),
    jsonb_build_object('fn', 'submit_application', 'a', $p$  v_fee jsonb;
BEGIN$p$, 'b', $p$  v_fee jsonb;
  v_set jsonb;
  v_item jsonb;
  v_missing text;
BEGIN$p$),
    jsonb_build_object('fn', 'submit_application', 'a', $p$  IF v_app.status NOT IN ('draft', 'in_progress') AND NOT v_is_resub THEN$p$, 'b', $p$  -- Already submitted and under review: never submit twice (direct calls included).
  IF v_app.status IN ('in_progress','submitted') AND v_app.submitted_at IS NOT NULL THEN
    RETURN jsonb_build_object(
      'error','This application has already been submitted and is under regulator review',
      'code','ALREADY_SUBMITTED','http',409);
  END IF;

  IF v_app.status NOT IN ('draft', 'in_progress') AND NOT v_is_resub THEN$p$),
    jsonb_build_object('fn', 'submit_application', 'a', $p$  v_effective_regulator := public._resolve_effective_regulator(
    v_app.regulator_id, v_sector_id, v_category_id
  );
$p$, 'b', $p$  v_effective_regulator := public._resolve_effective_regulator(
    v_app.regulator_id, v_sector_id, v_category_id
  );

  -- Initial licensing: the server owns the form requirement set. Pin it now if
  -- no classification change has pinned it yet (post-licensing is untouched).
  IF NOT v_is_post_license AND NOT EXISTS (
       SELECT 1 FROM public.application_form_requirements WHERE application_id = _application_id) THEN
    v_set := public.application_resolve_form_set(
               v_effective_regulator, v_sector_id, v_sub_sector_id, v_category_id,
               v_app.license_type, COALESCE(v_app.data->>'application_type','pre_license'));
    FOR v_item IN SELECT * FROM jsonb_array_elements(COALESCE(v_set->'items','[]'::jsonb)) LOOP
      CONTINUE WHEN NULLIF(v_item->>'form_version_id','') IS NULL;
      INSERT INTO public.application_form_requirements
        (application_id, template_id, form_version_id, package_id, applicability_rule_id, is_required, sequence)
      VALUES (_application_id, (v_item->>'template_id')::uuid, (v_item->>'form_version_id')::uuid,
              NULLIF(v_set->>'package_id','')::uuid, NULLIF(v_set->>'applicability_rule_id','')::uuid,
              COALESCE((v_item->>'is_required')::boolean, true), COALESCE((v_item->>'sequence')::int, 0))
      ON CONFLICT (application_id, template_id) DO NOTHING;
    END LOOP;
  END IF;
$p$),
    jsonb_build_object('fn', 'submit_application', 'a', $p$   WHERE entity_id = _application_id
     AND entity_type = 'application';
$p$, 'b', $p$   WHERE entity_id = _application_id
     AND entity_type = 'application';

  -- Same transaction: link requirements to what was filed and refuse the whole
  -- submission if a required form is still unanswered (readiness uses these rows).
  IF NOT v_is_post_license THEN
    PERFORM public.application_reconcile_form_requirements(_application_id);
    SELECT string_agg(COALESCE(t.name, r.template_id::text), ', ' ORDER BY r.sequence)
      INTO v_missing
      FROM public.application_form_requirements r
      LEFT JOIN public.form_templates t ON t.id = r.template_id
     WHERE r.application_id = _application_id
       AND COALESCE(r.is_required, true)
       AND lower(COALESCE(r.status,'pending')) NOT IN ('complete','completed','submitted','approved','waived');
    IF v_missing IS NOT NULL THEN
      RAISE EXCEPTION 'REQUIRED_FORMS_INCOMPLETE: complete and save the current version of: %', v_missing
        USING ERRCODE = 'P0001';
    END IF;
  END IF;
$p$),
    jsonb_build_object('fn', 'perform_final_workflow_approval', 'a', $p$  v_readiness := public.application_licensing_readiness(_application_id);$p$, 'b', $p$  -- Readiness itself stays read-only; reconcile filed responses first, in this transaction.
  PERFORM public.application_reconcile_form_requirements(_application_id);
  v_readiness := public.application_licensing_readiness(_application_id);$p$),
    jsonb_build_object('fn', 'application_rfi_submit_response', 'a', $p$    OR public.can_mutate_application(v_uid, v_rfi.application_id)$p$, 'b', $p$    OR public.application_can_respond_rfi(v_uid, v_rfi.application_id)$p$),
    jsonb_build_object('fn', 'application_rfi_close', 'a', $p$  SELECT status INTO v_status FROM public.applications WHERE id = v_rfi.application_id;
  IF v_status IN ('info_requested', 'query_raised') THEN
    UPDATE public.applications
       SET status = 'under_review', updated_at = now()
     WHERE id = v_rfi.application_id;
    v_reverted := v_status;
  END IF;
$p$, 'b', $p$  -- Status restoration is owned by trg_application_rfi_closed_restores_status,
  -- which respects other open requests.
$p$),
    jsonb_build_object('fn', 'trg_application_rfi_open_sets_info_requested', 'a', $p$  v_status text;
$p$, 'b', $p$  v_status text;
  v_submitted timestamptz;
$p$),
    jsonb_build_object('fn', 'trg_application_rfi_open_sets_info_requested', 'a', $p$  SELECT a.status INTO v_status FROM public.applications a WHERE a.id = NEW.application_id;$p$, 'b', $p$  SELECT a.status, a.submitted_at INTO v_status, v_submitted FROM public.applications a WHERE a.id = NEW.application_id;$p$),
    jsonb_build_object('fn', 'trg_application_rfi_open_sets_info_requested', 'a', $p$  IF v_status = ANY (ARRAY['submitted','under_review','clarification_requested']) THEN$p$, 'b', $p$  -- 'in_progress' with a submission time is an application under review at a
  -- later workflow step; it must reopen for the applicant just like 'submitted'.
  IF v_status = ANY (ARRAY['submitted','under_review','clarification_requested'])
     OR (v_status = 'in_progress' AND v_submitted IS NOT NULL) THEN$p$),
    jsonb_build_object('fn', 'resolve_application_form_version', 'a', $p$  v_is_editable := COALESCE(lower(v_app.status), 'draft') IN ('draft', 'in_progress', 'resubmission_requested', 'query_raised');$p$, 'b', $p$  v_is_editable := public.application_applicant_can_edit(_application_id);$p$),
    jsonb_build_object('fn', 'set_application_fp_subject', 'a', $p$  IF NOT v_staff AND v_app.status NOT IN
       ('draft','in_progress','resubmission_requested','resubmission_required',
        'returned_for_correction','info_requested','query_raised') THEN$p$, 'b', $p$  IF NOT v_staff AND NOT public.application_applicant_can_edit(_application_id) THEN$p$),
    jsonb_build_object('fn', 'set_application_establishment_target', 'a', $p$  SELECT * INTO v_lic FROM public.licenses WHERE id = NULLIF(v_app.data->>'license_id','')::uuid;$p$, 'b', $p$  IF NOT public.has_permission(v_uid,'license_management','edit')
     AND NOT public.application_applicant_can_edit(_application_id) THEN
    RAISE EXCEPTION 'APPLICATION_NOT_EDITABLE' USING ERRCODE = '42501',
      DETAIL = 'the filing is under review and can no longer be changed';
  END IF;

  SELECT * INTO v_lic FROM public.licenses WHERE id = NULLIF(v_app.data->>'license_id','')::uuid;$p$)
  );
  v_p jsonb; v_fn text; v_oid oid; v_def text; v_n int;
  v_defs jsonb := '{}'::jsonb;
BEGIN
  FOR v_p IN SELECT * FROM jsonb_array_elements(v_patches) LOOP
    v_fn := v_p->>'fn';
    IF v_defs ? v_fn THEN
      v_def := v_defs->>v_fn;
    ELSE
      SELECT count(*) INTO v_n FROM pg_proc p
       WHERE p.pronamespace = 'public'::regnamespace AND p.proname = v_fn;
      IF v_n <> 1 THEN RAISE EXCEPTION 'patch: % has % definitions', v_fn, v_n; END IF;
      SELECT p.oid INTO v_oid FROM pg_proc p
       WHERE p.pronamespace = 'public'::regnamespace AND p.proname = v_fn;
      v_def := pg_get_functiondef(v_oid);
    END IF;
    v_n := (length(v_def) - length(replace(v_def, v_p->>'a', ''))) / length(v_p->>'a');
    IF v_n <> 1 THEN
      RAISE EXCEPTION 'patch: expected exactly one match in % but found % for: %', v_fn, v_n, left(v_p->>'a', 80);
    END IF;
    v_defs := v_defs || jsonb_build_object(v_fn, replace(v_def, v_p->>'a', v_p->>'b'));
  END LOOP;
  FOR v_fn IN SELECT jsonb_object_keys(v_defs) LOOP
    EXECUTE v_defs->>v_fn;
  END LOOP;
END
$patch$;

-- RFI responses: applicants answer only through application_rfi_submit_response.
DROP POLICY IF EXISTS application_rfi_responses_write ON public.application_rfi_responses;
CREATE POLICY application_rfi_responses_write ON public.application_rfi_responses
  FOR ALL TO authenticated
  USING (public.is_super_admin(auth.uid())
         OR public.has_permission(auth.uid(), 'application_management', 'edit')
         OR public.has_permission(auth.uid(), 'application_management', 'workflow_action'))
  WITH CHECK (submitted_by = auth.uid()
         AND (public.is_super_admin(auth.uid())
              OR public.has_permission(auth.uid(), 'application_management', 'edit')
              OR public.has_permission(auth.uid(), 'application_management', 'workflow_action')));

-- Form responses of an application follow the application's editability.
CREATE OR REPLACE FUNCTION public.tg_form_responses_application_lock()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_app uuid;
  v_apps uuid[] := '{}';
BEGIN
  IF COALESCE(current_setting('app.workflow_mutation_context', true), '') = 'trusted' OR v_uid IS NULL THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF TG_OP IN ('UPDATE','DELETE') AND OLD.entity_type = 'application' AND OLD.entity_id IS NOT NULL THEN
    v_apps := v_apps || OLD.entity_id;
  END IF;
  IF TG_OP IN ('INSERT','UPDATE') AND NEW.entity_type = 'application' AND NEW.entity_id IS NOT NULL THEN
    v_apps := v_apps || NEW.entity_id;
  END IF;
  FOREACH v_app IN ARRAY v_apps LOOP
    IF EXISTS (SELECT 1 FROM public.applications a WHERE a.id = v_app)
       AND NOT public.application_applicant_can_edit(v_app)
       AND NOT public.is_super_admin(v_uid)
       AND NOT public.has_permission(v_uid, 'application_management', 'edit') THEN
      RAISE EXCEPTION 'APPLICATION_LOCKED: This application has been submitted and its forms can no longer be changed.'
        USING ERRCODE = '42501';
    END IF;
  END LOOP;
  RETURN COALESCE(NEW, OLD);
END $fn$;
REVOKE ALL ON FUNCTION public.tg_form_responses_application_lock() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_form_responses_application_lock ON public.form_responses;
CREATE TRIGGER trg_form_responses_application_lock
  BEFORE INSERT OR UPDATE OR DELETE ON public.form_responses
  FOR EACH ROW EXECUTE FUNCTION public.tg_form_responses_application_lock();

-- Staff-facing readiness view: same server check the approval uses, read-only.
CREATE OR REPLACE FUNCTION public.application_licensing_readiness_view(_application_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL OR NOT (
       public.is_super_admin(v_uid)
       OR (public.has_permission(v_uid, 'application_management', 'view')
           AND NOT public.has_external_role(v_uid)
           AND public.can_read_application(v_uid, _application_id))) THEN
    RAISE EXCEPTION 'FORBIDDEN' USING ERRCODE = '42501';
  END IF;
  RETURN public.application_licensing_readiness(_application_id);
END $fn$;
REVOKE ALL ON FUNCTION public.application_licensing_readiness_view(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.application_licensing_readiness_view(uuid) TO authenticated, service_role;

-- Payments: signed-in accounts hold no insert/update right on the table, so these
-- two permissive rules were dormant. Removed so a future grant cannot open them.
DROP POLICY IF EXISTS "Users insert own payments" ON public.payments;
DROP POLICY IF EXISTS "Users update own pending payments" ON public.payments;
DO $chk$
BEGIN
  IF has_table_privilege('authenticated','public.payments','INSERT')
     OR has_table_privilege('authenticated','public.payments','UPDATE') THEN
    RAISE EXCEPTION 'payments is directly writable by signed-in accounts; review before continuing';
  END IF;
END $chk$;

-- ============================ self-test (rolled back) ============================
DO $selftest$
DECLARE
  v_applicant uuid := '3222e52d-572e-4570-ac6c-547a5e4f9655';
  v_staff     uuid := '5f810338-8f97-4a04-9b8e-784e4ae867af';
  v_sector    uuid := '17a9fbec-5377-4f3d-a7b8-e2c357966d23';
  v_sub       uuid := 'fb630e15-a4a6-43d8-b002-ade1039f9edc';
  v_cat       uuid := '35a1df09-d480-4ff5-998a-1a0d91acbe21';
  v_qa_reg    uuid := '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece';
  v_tpl       uuid := '75f8e526-951c-47be-b74a-2cddca8a5a70';
  v_app uuid; v_res jsonb; v_cnt int; v_status text; v_pre text; v_reg uuid; v_ver uuid;
  v_resp uuid; v_rfi uuid; v_rfi2 uuid; v_item uuid; v_hit boolean; v_data jsonb; v_msg text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_applicant)
     OR NOT EXISTS (SELECT 1 FROM public.form_templates WHERE id = v_tpl AND status = 'published' AND category_id = v_cat)
     OR NOT EXISTS (SELECT 1 FROM public.regulators WHERE id = v_qa_reg)
     OR NOT EXISTS (SELECT 1 FROM public.currencies WHERE code = 'XCD' AND is_active) THEN
    RAISE NOTICE 'SELFTEST skipped: fixtures not present';
    RETURN;
  END IF;

  BEGIN
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_applicant, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_applicant::text, true);

    INSERT INTO public.applications (applicant_id, license_type, regulator_id, status, data)
    VALUES (v_applicant, 'Credit Unions - Credit Union - Credit Union', v_qa_reg, 'draft',
            jsonb_build_object('source','selftest'))
    RETURNING id INTO v_app;

    -- S0/S1: before submission the applicant can classify and save; the server pins
    -- the form of the regulator that owns the sector and stores that regulator.
    v_res := public.application_classification_update(v_app, v_sector, v_sub, v_cat, NULL);
    IF NOT COALESCE((v_res->>'success')::boolean, false) THEN RAISE EXCEPTION 'SELFTEST S0 classification: %', v_res; END IF;
    SELECT count(*), max(form_version_id::text)::uuid INTO v_cnt, v_ver
      FROM public.application_form_requirements WHERE application_id = v_app AND template_id = v_tpl;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'SELFTEST S1: requirement not pinned (%)', v_cnt; END IF;
    SELECT regulator_id INTO v_reg FROM public.applications WHERE id = v_app;
    IF v_reg IS DISTINCT FROM (SELECT regulator_id FROM public.sectors WHERE id = v_sector) THEN
      RAISE EXCEPTION 'SELFTEST S1: regulator not aligned to sector owner';
    END IF;
    PERFORM public.application_draft_save(v_app, jsonb_build_object('sector_id', v_sector, 'sub_sector_id', v_sub, 'category_id', v_cat, 'note', 'edited before payment'), NULL, NULL);
    SELECT data INTO v_data FROM public.applications WHERE id = v_app;
    IF NOT (v_data ? 'form_template_ids') OR v_data->>'note' IS DISTINCT FROM 'edited before payment' THEN
      RAISE EXCEPTION 'SELFTEST S0: draft save lost server form list or did not save';
    END IF;

    INSERT INTO public.payments (application_id, user_id, amount, currency, status, payment_method, paid_at)
    VALUES (v_app, v_applicant, 100, 'XCD', 'completed', 'bank_transfer', now());

    -- S2: required form unanswered -> submission refused, nothing persisted.
    v_hit := false;
    BEGIN
      v_res := public.submit_application(v_app, 'selftest');
      RAISE EXCEPTION 'SELFTEST S2: submission was not refused: %', v_res;
    EXCEPTION WHEN OTHERS THEN
      v_msg := SQLERRM;
      v_hit := v_msg LIKE 'REQUIRED_FORMS_INCOMPLETE%';
      IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S2 unexpected: %', v_msg; END IF;
    END;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    SELECT status INTO v_status FROM public.applications WHERE id = v_app;
    IF v_status NOT IN ('draft','in_progress') THEN RAISE EXCEPTION 'SELFTEST S2: status moved to %', v_status; END IF;

    INSERT INTO public.form_responses (template_id, version_id, user_id, response_data, status, entity_type, entity_id)
    VALUES (v_tpl, v_ver, v_applicant, '{"selftest":true}'::jsonb, 'draft', 'application', v_app)
    RETURNING id INTO v_resp;

    -- S1: submission succeeds, requirement linked.
    v_res := public.submit_application(v_app, 'selftest');
    IF NOT COALESCE((v_res->>'success')::boolean, false) THEN RAISE EXCEPTION 'SELFTEST S1 submit: %', v_res; END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    IF NOT EXISTS (SELECT 1 FROM public.application_form_requirements
                    WHERE application_id = v_app AND template_id = v_tpl AND status = 'SUBMITTED' AND response_id = v_resp) THEN
      RAISE EXCEPTION 'SELFTEST S1: requirement not reconciled';
    END IF;

    -- S5/S7: under review everything is refused, including a second submit.
    v_res := public.application_classification_update(v_app, v_sector, v_sub, v_cat, NULL);
    IF v_res->>'code' IS DISTINCT FROM 'APPLICATION_NOT_EDITABLE' THEN RAISE EXCEPTION 'SELFTEST S5 classification: %', v_res; END IF;
    v_hit := false;
    BEGIN PERFORM public.application_draft_save(v_app, '{"x":1}'::jsonb, NULL, NULL);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S5: draft save accepted under review'; END IF;
    v_hit := false;
    BEGIN UPDATE public.form_responses SET response_data = '{"tampered":true}'::jsonb WHERE id = v_resp;
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S5: form response update accepted under review'; END IF;
    v_hit := false;
    BEGIN INSERT INTO public.form_responses (template_id, version_id, user_id, status, entity_type, entity_id)
          VALUES (v_tpl, v_ver, v_applicant, 'draft', 'application', v_app);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S5: form response insert accepted under review'; END IF;
    v_hit := false;
    BEGIN DELETE FROM public.form_responses WHERE id = v_resp;
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S5: form response delete accepted under review'; END IF;
    v_res := public.submit_application(v_app, 'selftest');
    IF v_res->>'code' IS DISTINCT FROM 'ALREADY_SUBMITTED' THEN RAISE EXCEPTION 'SELFTEST S7 duplicate submit: %', v_res; END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    SELECT count(*) INTO v_cnt FROM public.audit_logs
     WHERE entity_id = v_app::text AND action = 'application.submitted' AND metadata->>'source' = 'submit_application_rpc';
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'SELFTEST S7: % submissions recorded', v_cnt; END IF;

    -- S4: RFI raised at a later step (in progress + submitted).
    PERFORM set_config('app.workflow_mutation_context', 'trusted', true);
    UPDATE public.applications SET status = 'in_progress' WHERE id = v_app;
    PERFORM set_config('app.workflow_mutation_context', '', true);

    INSERT INTO public.application_rfis (application_id, raised_by, status, summary)
    VALUES (v_app, v_staff, 'open', 'selftest') RETURNING id INTO v_rfi;
    INSERT INTO public.application_rfi_items (rfi_id, ordinal, prompt) VALUES (v_rfi, 0, 'selftest') RETURNING id INTO v_item;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    SELECT status, data->>'pre_rfi_status' INTO v_status, v_pre FROM public.applications WHERE id = v_app;
    IF v_status <> 'info_requested' OR v_pre <> 'in_progress' THEN
      RAISE EXCEPTION 'SELFTEST S4: RFI did not reopen (% / %)', v_status, v_pre;
    END IF;

    -- S6: correction outstanding -> edits accepted, stash survives a browser save.
    PERFORM public.application_draft_save(v_app, jsonb_build_object('sector_id', v_sector, 'note', 'corrected'), NULL, NULL);
    IF (SELECT data->>'pre_rfi_status' FROM public.applications WHERE id = v_app) IS DISTINCT FROM 'in_progress' THEN
      RAISE EXCEPTION 'SELFTEST S6: pre-RFI status lost by draft save';
    END IF;
    UPDATE public.form_responses SET response_data = '{"corrected":true}'::jsonb WHERE id = v_resp;

    -- S4: an unrelated account is refused; the applicant answers once.
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', gen_random_uuid(), 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', (current_setting('request.jwt.claims', true)::jsonb->>'sub'), true);
    v_hit := false;
    BEGIN PERFORM public.application_rfi_submit_response(v_item, 'not mine', '{}'::uuid[]);
    EXCEPTION WHEN OTHERS THEN v_hit := SQLERRM LIKE 'Not authorised%'; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S4: unrelated account could respond'; END IF;

    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_applicant, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_applicant::text, true);
    v_res := public.application_rfi_submit_response(v_item, 'answer', '{}'::uuid[]);
    IF NOT COALESCE((v_res->>'all_items_done')::boolean, false) THEN RAISE EXCEPTION 'SELFTEST S4 respond: %', v_res; END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    v_hit := false;
    BEGIN PERFORM public.application_rfi_submit_response(v_item, 'again', '{}'::uuid[]);
    EXCEPTION WHEN OTHERS THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S4: repeat answer accepted'; END IF;

    -- Final answer restores the prior status and locks again.
    SELECT status INTO v_status FROM public.applications WHERE id = v_app;
    IF v_status <> 'in_progress' THEN RAISE EXCEPTION 'SELFTEST S6: status after answer is %', v_status; END IF;
    v_hit := false;
    BEGIN PERFORM public.application_draft_save(v_app, '{"x":2}'::jsonb, NULL, NULL);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST S6: editable after RFI answered'; END IF;

    -- S6: two open requests; closing one keeps it open, closing the last locks.
    INSERT INTO public.application_rfis (application_id, raised_by, status, summary)
    VALUES (v_app, v_staff, 'open', 'selftest A') RETURNING id INTO v_rfi;
    INSERT INTO public.application_rfis (application_id, raised_by, status, summary)
    VALUES (v_app, v_staff, 'open', 'selftest B') RETURNING id INTO v_rfi2;
    UPDATE public.application_rfis SET status = 'closed', closed_by = v_staff, closed_at = now() WHERE id = v_rfi;
    SELECT status INTO v_status FROM public.applications WHERE id = v_app;
    IF v_status <> 'info_requested' THEN RAISE EXCEPTION 'SELFTEST S6: locked while a request is still open (%)', v_status; END IF;
    UPDATE public.application_rfis SET status = 'closed', closed_by = v_staff, closed_at = now() WHERE id = v_rfi2;
    SELECT status INTO v_status FROM public.applications WHERE id = v_app;
    IF v_status <> 'in_progress' THEN RAISE EXCEPTION 'SELFTEST S6: not locked after last closure (%)', v_status; END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);

    -- S6: resubmission while a correction is outstanding, then locked again.
    INSERT INTO public.application_rfis (application_id, raised_by, status, summary)
    VALUES (v_app, v_staff, 'open', 'selftest C');
    PERFORM set_config('app.workflow_mutation_context', '', true);
    v_res := public.submit_application(v_app, 'selftest resubmit');
    IF NOT COALESCE((v_res->>'success')::boolean, false) OR NOT COALESCE((v_res->>'is_resubmission')::boolean, false) THEN
      RAISE EXCEPTION 'SELFTEST S6 resubmit: %', v_res;
    END IF;
    PERFORM set_config('app.workflow_mutation_context', '', true);
    v_res := public.application_classification_update(v_app, v_sector, v_sub, v_cat, NULL);
    IF v_res->>'code' IS DISTINCT FROM 'APPLICATION_NOT_EDITABLE' THEN RAISE EXCEPTION 'SELFTEST S6 after resubmit: %', v_res; END IF;

    RAISE EXCEPTION 'SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'SELFTEST_ROLLBACK' THEN RAISE; END IF;
  END;

  PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('request.jwt.claim.sub', '', true);
  PERFORM set_config('app.workflow_mutation_context', '', true);
END
$selftest$;
