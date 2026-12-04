import re
s=open('pre-change-functions.dump.txt').read()
d=dict(re.findall(r'--@@FN (\w+)\n(.*?)\n--@@END', s, re.S))
def rep(name, a, b, count=1):
    assert d[name].count(a)==count, (name, a[:50], d[name].count(a))
    d[name]=d[name].replace(a,b)
def resub(name, pat, b):
    new,n=re.subn(pat,lambda m:b,d[name],flags=re.S)
    assert n==1,(name,pat[:40],n); d[name]=new

# --- classification
rep('application_classification_update',
"""  v_editable := coalesce(lower(v_app.status),'draft')
                in ('draft','in_progress','resubmission_requested','query_raised');""",
"""  -- One server rule for every caller: unsubmitted, or a correction is outstanding.
  v_editable := public.application_applicant_can_edit(_application_id);""")
rep('application_classification_update',"  v_pruned int := 0;\n","  v_pruned int := 0;\n  v_reg uuid;\n")
rep('application_classification_update',
"""  v_set := public.application_resolve_form_set(
             v_app.regulator_id, _sector_id,""",
"""  -- Forms belong to the regulator that owns the selected sector/category
  -- (same rule as submission), not to whatever regulator the draft started under.
  v_reg := public._resolve_effective_regulator(v_app.regulator_id, _sector_id, _category_id);

  v_set := public.application_resolve_form_set(
             v_reg, _sector_id,""")
rep('application_classification_update',
"""         license_type = coalesce(nullif(_license_type,''), license_type),
         updated_at = now()""",
"""         license_type = coalesce(nullif(_license_type,''), license_type),
         regulator_id = coalesce(v_reg, regulator_id),
         updated_at = now()""")

# --- draft save
resub('application_draft_save',
r"  IF COALESCE\(v_app\.status, 'draft'\) NOT IN \(.*?(?=  UPDATE public\.applications)",
"""  IF NOT public.is_super_admin(v_uid)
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

""")

# --- submit
rep('submit_application',"         regulator_id, data\n    INTO v_app","         regulator_id, data, submitted_at\n    INTO v_app")
rep('submit_application',"  v_fee jsonb;\nBEGIN","  v_fee jsonb;\n  v_set jsonb;\n  v_item jsonb;\n  v_missing text;\nBEGIN")
rep('submit_application',
"  IF v_app.status NOT IN ('draft', 'in_progress') AND NOT v_is_resub THEN",
"""  -- Already submitted and under review: never submit twice (direct calls included).
  IF v_app.status IN ('in_progress','submitted') AND v_app.submitted_at IS NOT NULL THEN
    RETURN jsonb_build_object(
      'error','This application has already been submitted and is under regulator review',
      'code','ALREADY_SUBMITTED','http',409);
  END IF;

  IF v_app.status NOT IN ('draft', 'in_progress') AND NOT v_is_resub THEN""")
rep('submit_application',
"""  v_effective_regulator := public._resolve_effective_regulator(
    v_app.regulator_id, v_sector_id, v_category_id
  );
""",
"""  v_effective_regulator := public._resolve_effective_regulator(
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
""")
rep('submit_application',
"""   WHERE entity_id = _application_id
     AND entity_type = 'application';
""",
"""   WHERE entity_id = _application_id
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
""")

# --- final approval
rep('perform_final_workflow_approval',
"  v_readiness := public.application_licensing_readiness(_application_id);",
"""  -- Readiness itself stays read-only; reconcile filed responses first, in this transaction.
  PERFORM public.application_reconcile_form_requirements(_application_id);
  v_readiness := public.application_licensing_readiness(_application_id);""")

# --- RFI
rep('application_rfi_submit_response',
"    OR public.can_mutate_application(v_uid, v_rfi.application_id)",
"    OR public.application_can_respond_rfi(v_uid, v_rfi.application_id)")
resub('application_rfi_close',
r"  SELECT status INTO v_status FROM public\.applications WHERE id = v_rfi\.application_id;\n.*?END IF;\n",
"  -- Status restoration is owned by trg_application_rfi_closed_restores_status,\n  -- which respects other open requests.\n")
rep('trg_application_rfi_open_sets_info_requested',"  v_status text;\n","  v_status text;\n  v_submitted timestamptz;\n")
rep('trg_application_rfi_open_sets_info_requested',
"  SELECT a.status INTO v_status FROM public.applications a WHERE a.id = NEW.application_id;",
"  SELECT a.status, a.submitted_at INTO v_status, v_submitted FROM public.applications a WHERE a.id = NEW.application_id;")
rep('trg_application_rfi_open_sets_info_requested',
"  IF v_status = ANY (ARRAY['submitted','under_review','clarification_requested']) THEN",
"""  -- 'in_progress' with a submission time is an application under review at a
  -- later workflow step; it must reopen for the applicant just like 'submitted'.
  IF v_status = ANY (ARRAY['submitted','under_review','clarification_requested'])
     OR (v_status = 'in_progress' AND v_submitted IS NOT NULL) THEN""")

# --- other edit routes
rep('resolve_application_form_version',
"  v_is_editable := COALESCE(lower(v_app.status), 'draft') IN ('draft', 'in_progress', 'resubmission_requested', 'query_raised');",
"  v_is_editable := public.application_applicant_can_edit(_application_id);")
resub('set_application_fp_subject',
r"  IF NOT v_staff AND v_app\.status NOT IN\s+\('draft','in_progress','resubmission_requested','resubmission_required',\s+'returned_for_correction','info_requested','query_raised'\) THEN",
"  IF NOT v_staff AND NOT public.application_applicant_can_edit(_application_id) THEN")
rep('set_application_establishment_target',
"  SELECT * INTO v_lic FROM public.licenses WHERE id = NULLIF(v_app.data->>'license_id','')::uuid;",
"""  IF NOT public.has_permission(v_uid,'license_management','edit')
     AND NOT public.application_applicant_can_edit(_application_id) THEN
    RAISE EXCEPTION 'APPLICATION_NOT_EDITABLE' USING ERRCODE = '42501',
      DETAIL = 'the filing is under review and can no longer be changed';
  END IF;

  SELECT * INTO v_lic FROM public.licenses WHERE id = NULLIF(v_app.data->>'license_id','')::uuid;""")

head=open('head.sql').read(); tail=open('tail.sql').read()
order=['application_classification_update','application_draft_save','submit_application','perform_final_workflow_approval','application_rfi_submit_response','application_rfi_close','trg_application_rfi_open_sets_info_requested','resolve_application_form_version','set_application_fp_subject','set_application_establishment_target']
body='\n\n'.join(d[n].rstrip()+';' for n in order)
open('0071_licensing_lifecycle.sql','w').write(head+'\n\n'+body+'\n\n'+tail)
print('ok', len(head+body+tail))
