CREATE OR REPLACE FUNCTION public.post_license_answer_payload(_value jsonb, _data_type text)
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path = public AS $$
 SELECT CASE WHEN _value IS NULL OR _value = 'null'::jsonb THEN '{}'::jsonb
 WHEN jsonb_typeof(_value) IN ('object','array') THEN jsonb_build_object('value_json',_value)
 WHEN upper(coalesce(_data_type,'')) IN ('NUMBER','DECIMAL','NUMERIC','INTEGER') THEN jsonb_build_object('value_number', (_value #>> '{}')::numeric)
 WHEN upper(coalesce(_data_type,'')) = 'BOOLEAN' THEN jsonb_build_object('value_boolean',(_value #>> '{}')::boolean)
 WHEN upper(coalesce(_data_type,'')) = 'DATE' THEN jsonb_build_object('value_date',(_value #>> '{}')::date)
 WHEN upper(coalesce(_data_type,'')) = 'UUID' THEN jsonb_build_object('value_uuid',(_value #>> '{}')::uuid)
 ELSE jsonb_build_object('value_text',_value #>> '{}') END
$$;
REVOKE ALL ON FUNCTION public.post_license_answer_payload(jsonb,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.post_license_answer_payload(jsonb,text) TO authenticated,service_role;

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
     SELECT DISTINCT ON (d.id) d.id,d.field_key,d.data_concept_id,c.data_type,f.field_type
     FROM public.form_fields f JOIN public.form_field_definitions d
       ON d.template_id=v_form.key::uuid AND d.field_key=f.field_name AND d.is_active
     JOIN public.data_concepts c ON c.id=d.data_concept_id AND c.is_active
     WHERE f.version_id=v_version ORDER BY d.id,f.sort_order,f.id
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
REVOKE ALL ON FUNCTION public.post_license_answers_normalize_internal() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.post_license_answers_normalize_internal() TO service_role;
CREATE TRIGGER zz_post_license_answers_normalize AFTER UPDATE OF data ON public.applications
FOR EACH ROW WHEN (OLD.data IS DISTINCT FROM NEW.data) EXECUTE FUNCTION public.post_license_answers_normalize_internal();
