CREATE OR REPLACE FUNCTION public.post_license_answers_normalize_internal()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_form record; v_field record; v_row record; v_version uuid; v_response uuid; v_payload jsonb; v_value jsonb;
BEGIN
 IF NEW.data->>'type' <> 'post_license' OR NULLIF(NEW.data->>'license_id','') IS NULL
 OR NEW.submitted_at IS NOT NULL OR NEW.status NOT IN ('draft','in_progress','pending')
 OR jsonb_typeof(NEW.data->'forms_data') <> 'object' THEN RETURN NEW; END IF;
 FOR v_form IN SELECT key,value FROM jsonb_each(NEW.data->'forms_data') LOOP
   IF jsonb_typeof(v_form.value) <> 'object' THEN CONTINUE; END IF;
   v_version := NULLIF(NEW.data->'form_version_ids'->>v_form.key,'')::uuid;
   -- Only the application's actual pinned version is an authority, never a supplied latest version.
   IF v_version IS NULL OR NOT EXISTS (
     SELECT 1 FROM public.application_form_versions p JOIN public.form_versions f ON f.id=p.version_id
     WHERE p.application_id=NEW.id AND p.template_id=v_form.key::uuid AND p.version_id=v_version
     AND p.status='active' AND f.template_id=p.template_id AND f.status IN ('published','archived')
   ) THEN CONTINUE; END IF;
   SELECT id INTO v_response FROM public.form_responses WHERE entity_type='application' AND entity_id=NEW.id
     AND template_id=v_form.key::uuid AND version_id=v_version ORDER BY created_at DESC,id LIMIT 1 FOR UPDATE;
   IF v_response IS NULL THEN
     INSERT INTO public.form_responses(template_id,version_id,user_id,response_data,status,entity_type,entity_id)
     VALUES(v_form.key::uuid,v_version,NEW.applicant_id,v_form.value,'draft','application',NEW.id) RETURNING id INTO v_response;
   ELSE
     UPDATE public.form_responses SET response_data=v_form.value,updated_at=now() WHERE id=v_response;
   END IF;
   DELETE FROM public.form_submission_values WHERE response_id=v_response;
   FOR v_field IN
     SELECT DISTINCT ON (d.id) d.id,d.field_key,d.data_concept_id,c.data_type,f.value->>'type' AS field_type
     FROM jsonb_array_elements(COALESCE(public.form_version_sections(v_version),'[]'::jsonb)) sec
     CROSS JOIN LATERAL jsonb_array_elements(COALESCE(sec.value->'fields','[]'::jsonb)) f
     JOIN public.form_field_definitions d
       ON d.template_id=v_form.key::uuid AND d.field_key=f.value->>'fieldName' AND d.is_active
     JOIN public.data_concepts c ON c.id=d.data_concept_id AND c.is_active
     ORDER BY d.id
   LOOP
     v_value := v_form.value->v_field.field_key;
     IF v_value IS NULL OR v_value='null'::jsonb OR v_value='""'::jsonb THEN CONTINUE; END IF;
     FOR v_row IN SELECT value,ordinality FROM jsonb_array_elements(
       CASE WHEN v_field.field_type='table' AND jsonb_typeof(v_value)='array' THEN v_value ELSE jsonb_build_array(v_value) END
     ) WITH ORDINALITY LOOP
       IF v_row.value='{}'::jsonb OR v_row.value='null'::jsonb THEN CONTINUE; END IF;
       v_payload := public.post_license_answer_payload(v_row.value,v_field.data_type);
       INSERT INTO public.form_submission_values(response_id,form_version_id,form_field_definition_id,data_concept_id,
         legacy_field_name,value_text,value_number,value_date,value_boolean,value_uuid,value_json,repeat_index)
       VALUES(v_response,v_version,v_field.id,v_field.data_concept_id,v_field.field_key,
         v_payload->>'value_text',NULLIF(v_payload->>'value_number','')::numeric,NULLIF(v_payload->>'value_date','')::date,
         NULLIF(v_payload->>'value_boolean','')::boolean,NULLIF(v_payload->>'value_uuid','')::uuid,v_payload->'value_json',
         CASE WHEN v_field.field_type='table' THEN v_row.ordinality::int-1 ELSE NULL END);
     END LOOP;
   END LOOP;
 END LOOP;
 RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.rdm_backfill_field_definitions(_template_id uuid DEFAULT NULL::uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid; v_created int; v_linked int;
BEGIN
 v_uid := public.rdm_require('form_management','edit');
 PERFORM set_config('app.form_publish_context','trusted',true);
 INSERT INTO public.form_field_definitions(template_id,field_key,label_hint,is_published,is_active)
 SELECT DISTINCT ON (v.template_id,f.value->>'fieldName') v.template_id,f.value->>'fieldName',f.value->>'label',
   EXISTS(SELECT 1 FROM public.form_versions p WHERE p.template_id=v.template_id AND p.status='published'),true
 FROM public.form_versions v
 CROSS JOIN LATERAL jsonb_array_elements(COALESCE(public.form_version_sections(v.id),'[]'::jsonb)) sec
 CROSS JOIN LATERAL jsonb_array_elements(COALESCE(sec.value->'fields','[]'::jsonb)) f
 WHERE (_template_id IS NULL OR v.template_id=_template_id) AND COALESCE(f.value->>'fieldName','')<>''
 AND NOT EXISTS(SELECT 1 FROM public.form_field_definitions d WHERE d.template_id=v.template_id AND d.field_key=f.value->>'fieldName')
 ORDER BY v.template_id,f.value->>'fieldName',v.created_at;
 GET DIAGNOSTICS v_created=ROW_COUNT;
 UPDATE public.form_fields f SET form_field_definition_id=d.id
 FROM public.form_versions v,public.form_field_definitions d
 WHERE v.id=f.version_id AND d.template_id=v.template_id AND d.field_key=f.field_name
 AND f.form_field_definition_id IS NULL AND (_template_id IS NULL OR v.template_id=_template_id);
 GET DIAGNOSTICS v_linked=ROW_COUNT;
 INSERT INTO public.rdm_migration_decisions(target_type,target_id,decision,canonical_value,reason,affected_rows,decided_by)
 VALUES('form_field_backfill',_template_id,'EXACTLY_MAPPED',jsonb_build_object('definitions_created',v_created,'fields_linked',v_linked),
 'Deterministic field identity from serving form schema',v_created+v_linked,v_uid);
 RETURN jsonb_build_object('definitions_created',v_created,'fields_linked',v_linked);
END $$;
