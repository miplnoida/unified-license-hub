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
