DO $correction$
DECLARE
 v_app public.applications%ROWTYPE;
 v_assignment public.application_form_versions%ROWTYPE;
 v_requirement public.application_form_requirements%ROWTYPE;
 v_other jsonb;
 v_count integer;
BEGIN
 SELECT * INTO STRICT v_app FROM public.applications WHERE id='5830719e-671c-4183-80d7-bd1113eb4050' FOR UPDATE;
 IF v_app.application_number <> 'APP-2026-002051' OR v_app.status <> 'draft' OR v_app.submitted_at IS NOT NULL THEN RAISE EXCEPTION 'Application no longer eligible'; END IF;
 SELECT * INTO STRICT v_assignment FROM public.application_form_versions WHERE id='acb33e40-6b52-4bd3-815a-0f20e1b2812c' AND application_id=v_app.id AND template_id='20cd4c5f-6cd0-4510-ae51-8253fcb70bef' FOR UPDATE;
 IF v_assignment.status <> 'active' OR v_assignment.version_id <> '1da9bbd0-3332-49b8-a581-80282e986b02' THEN RAISE EXCEPTION 'Assignment changed'; END IF;
 SELECT * INTO STRICT v_requirement FROM public.application_form_requirements WHERE id='a01efc83-c1bd-4265-829f-ecffe261e633' AND application_id=v_app.id AND template_id=v_assignment.template_id FOR UPDATE;
 IF v_requirement.status <> 'PENDING' OR v_requirement.response_id IS NOT NULL OR v_requirement.form_version_id <> v_assignment.version_id THEN RAISE EXCEPTION 'Requirement changed'; END IF;
 IF EXISTS (SELECT 1 FROM public.form_responses WHERE entity_id=v_app.id) THEN RAISE EXCEPTION 'Saved responses require separate review'; END IF;
 IF v_app.data->'form_version_ids'->>v_assignment.template_id::text <> '7a53529c-16f6-413d-9f17-7f6e7d865dca' THEN RAISE EXCEPTION 'JSON reference changed'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.form_versions WHERE id='7a53529c-16f6-413d-9f17-7f6e7d865dca' AND template_id=v_assignment.template_id AND status='published' AND effective_from <= now() AND (effective_until IS NULL OR effective_until > now())) THEN RAISE EXCEPTION 'Target version unavailable'; END IF;
 SELECT jsonb_agg(to_jsonb(x) ORDER BY x.id) INTO v_other FROM public.application_form_versions x WHERE application_id=v_app.id AND id<>v_assignment.id;
 UPDATE public.application_form_versions SET version_id='7a53529c-16f6-413d-9f17-7f6e7d865dca', assigned_reason='admin_override' WHERE id=v_assignment.id;
 GET DIAGNOSTICS v_count = ROW_COUNT;
 IF v_count <> 1 THEN RAISE EXCEPTION 'Unexpected assignment count'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.application_form_requirements WHERE id=v_requirement.id AND form_version_id='7a53529c-16f6-413d-9f17-7f6e7d865dca' AND status='PENDING' AND response_id IS NULL) THEN RAISE EXCEPTION 'Requirement did not follow assignment'; END IF;
 IF (SELECT to_jsonb(a) FROM public.applications a WHERE id=v_app.id) IS DISTINCT FROM to_jsonb(v_app) THEN RAISE EXCEPTION 'Application changed unexpectedly'; END IF;
 IF (SELECT jsonb_agg(to_jsonb(x) ORDER BY x.id) FROM public.application_form_versions x WHERE application_id=v_app.id AND id<>v_assignment.id) IS DISTINCT FROM v_other THEN RAISE EXCEPTION 'Unrelated assignment changed'; END IF;
END;
$correction$;
