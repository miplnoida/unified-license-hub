-- An application keeps the form version it started with.
-- 1. resolve_application_form_version: a held version that is published or
--    archived is always kept (its availability window no longer matters); a
--    version already pinned as the application's requirement is honoured before
--    "latest"; only a withdrawn (non-published, non-archived) version is replaced.
-- 2. application_form_requirements: the pinned version follows the version the
--    application actually holds, so submission checks the original rules.

CREATE OR REPLACE FUNCTION public.resolve_application_form_version(_application_id uuid, _template_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app record;
  v_is_internal boolean;
  v_assignment_id uuid;
  v_held_id uuid;
  v_source text;
  v_held record;
  v_chosen record;
  v_now timestamptz := now();
  v_reason text;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('error','Not authenticated','code','UNAUTHORIZED','http',401);
  END IF;

  IF _application_id IS NULL OR _template_id IS NULL THEN
    RETURN jsonb_build_object('error','application_id and template_id are required','code','BAD_REQUEST','http',400);
  END IF;

  v_is_internal := public.has_role(v_uid, 'super_admin'::app_role)
                OR public.has_role(v_uid, 'admin'::app_role)
                OR public.has_role(v_uid, 'supervisor'::app_role)
                OR public.has_role(v_uid, 'licensing_officer'::app_role)
                OR public.has_role(v_uid, 'analyst'::app_role);

  SELECT id, applicant_id, data, status
    INTO v_app
    FROM public.applications
   WHERE id = _application_id
   FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('error','Application not found','code','NOT_FOUND','http',404);
  END IF;

  IF NOT v_is_internal AND v_app.applicant_id <> v_uid THEN
    RETURN jsonb_build_object('error','You do not have access to this application','code','FORBIDDEN','http',403);
  END IF;

  -- Which version does this application already hold for this form?
  SELECT afv.id, afv.version_id
    INTO v_assignment_id, v_held_id
    FROM public.application_form_versions afv
   WHERE afv.application_id = _application_id
     AND afv.template_id = _template_id
     AND afv.status = 'active'
   ORDER BY afv.created_at DESC
   LIMIT 1;

  IF v_assignment_id IS NOT NULL THEN
    v_source := 'assignment';
  ELSE
    v_held_id := NULLIF(COALESCE(v_app.data->'form_version_ids', '{}'::jsonb)->>(_template_id::text), '')::uuid;
    IF v_held_id IS NOT NULL THEN
      v_source := 'json';
    ELSE
      SELECT r.form_version_id
        INTO v_held_id
        FROM public.application_form_requirements r
        JOIN public.form_versions fv
          ON fv.id = r.form_version_id
         AND fv.template_id = _template_id
         AND fv.status IN ('published','archived')
       WHERE r.application_id = _application_id
         AND r.template_id = _template_id;
      IF v_held_id IS NOT NULL THEN
        v_source := 'requirement';
      END IF;
    END IF;
  END IF;

  IF v_held_id IS NOT NULL THEN
    SELECT id, template_id, version, semantic_version, status
      INTO v_held
      FROM public.form_versions
     WHERE id = v_held_id;

    IF NOT FOUND OR v_held.template_id IS DISTINCT FROM _template_id THEN
      RETURN jsonb_build_object(
        'error','The assigned form version could not be found. Please contact support.',
        'code','PINNED_VERSION_MISSING','http',404,
        'application_id', _application_id,
        'template_id', _template_id,
        'version_id', v_held_id
      );
    END IF;

    -- The original version is kept whenever it still exists as a published or
    -- archived version, and always for an application that can no longer be edited.
    IF v_held.status IN ('published','archived')
       OR NOT public.application_applicant_can_edit(_application_id) THEN
      IF v_source <> 'assignment' THEN
        INSERT INTO public.application_form_versions (
          application_id, template_id, version_id, assigned_reason, assigned_by, locked_at, status
        ) VALUES (
          _application_id, _template_id, v_held.id,
          CASE WHEN v_source = 'json' THEN 'migrated_from_json' ELSE 'latest_at_start' END,
          v_uid, v_now, 'active'
        )
        ON CONFLICT DO NOTHING;
      END IF;

      IF v_source = 'requirement' THEN
        UPDATE public.applications
           SET data = jsonb_set(
                 COALESCE(v_app.data, '{}'::jsonb),
                 '{form_version_ids}',
                 COALESCE(v_app.data->'form_version_ids', '{}'::jsonb) || jsonb_build_object(_template_id::text, v_held.id::text),
                 true)
         WHERE id = _application_id;
      END IF;

      RETURN jsonb_build_object(
        'success', true,
        'http', 200,
        'application_id', _application_id,
        'template_id', _template_id,
        'version_id', v_held.id,
        'version_number', v_held.version,
        'semantic_version', v_held.semantic_version,
        'assigned_reason', CASE WHEN v_source = 'requirement' THEN 'latest_at_start' ELSE 'resumed_existing' END,
        'was_existing_assignment', v_source <> 'requirement'
      );
    END IF;
  END IF;

  -- No version held yet (a new application), or the held one was withdrawn:
  -- use the newest published version whose start date has arrived.
  SELECT fv.id, fv.version, fv.semantic_version
    INTO v_chosen
    FROM public.form_versions fv
   WHERE fv.template_id = _template_id
     AND fv.status = 'published'
     AND (fv.effective_from IS NULL OR fv.effective_from <= v_now)
     AND (
       fv.effective_until IS NULL
       OR (date_trunc('day', fv.effective_until) + interval '1 day' - interval '1 microsecond') >= v_now
     )
   ORDER BY fv.version DESC, COALESCE(fv.published_at, fv.created_at) DESC, fv.id DESC
   LIMIT 1;

  IF NOT FOUND THEN
    IF v_source = 'assignment' THEN
      RETURN jsonb_build_object(
        'success', true,
        'http', 200,
        'application_id', _application_id,
        'template_id', _template_id,
        'version_id', v_held.id,
        'version_number', v_held.version,
        'semantic_version', v_held.semantic_version,
        'assigned_reason', 'resumed_existing',
        'was_existing_assignment', true
      );
    END IF;
    RETURN jsonb_build_object(
      'error','No active form version is available for this form. Please contact support.',
      'code','NO_ACTIVE_VERSION','http',409,
      'application_id', _application_id,
      'template_id', _template_id
    );
  END IF;

  v_reason := CASE WHEN v_held_id IS NOT NULL THEN 'repinned_after_archive' ELSE 'latest_at_start' END;

  IF v_assignment_id IS NOT NULL THEN
    UPDATE public.application_form_versions
       SET status = 'superseded'
     WHERE id = v_assignment_id;
  END IF;

  INSERT INTO public.application_form_versions (
    application_id, template_id, version_id, assigned_reason, assigned_by, locked_at, status
  ) VALUES (
    _application_id, _template_id, v_chosen.id, v_reason, v_uid, v_now, 'active'
  )
  ON CONFLICT DO NOTHING;

  UPDATE public.applications
     SET data = jsonb_set(
           COALESCE(v_app.data, '{}'::jsonb),
           '{form_version_ids}',
           COALESCE(v_app.data->'form_version_ids', '{}'::jsonb) || jsonb_build_object(_template_id::text, v_chosen.id::text),
           true)
   WHERE id = _application_id;

  RETURN jsonb_build_object(
    'success', true,
    'http', 200,
    'application_id', _application_id,
    'template_id', _template_id,
    'version_id', v_chosen.id,
    'version_number', v_chosen.version,
    'semantic_version', v_chosen.semantic_version,
    'assigned_reason', v_reason,
    'was_existing_assignment', false
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.application_form_requirement_keep_started_version()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_held uuid;
BEGIN
  SELECT afv.version_id
    INTO v_held
    FROM public.application_form_versions afv
    JOIN public.form_versions fv
      ON fv.id = afv.version_id
     AND fv.template_id = NEW.template_id
     AND fv.status IN ('published','archived')
   WHERE afv.application_id = NEW.application_id
     AND afv.template_id = NEW.template_id
     AND afv.status = 'active'
   ORDER BY afv.created_at DESC
   LIMIT 1;

  IF v_held IS NOT NULL THEN
    NEW.form_version_id := v_held;
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.application_form_requirement_keep_started_version() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_application_form_requirement_keep_started_version ON public.application_form_requirements;
CREATE TRIGGER trg_application_form_requirement_keep_started_version
  BEFORE INSERT OR UPDATE OF form_version_id ON public.application_form_requirements
  FOR EACH ROW EXECUTE FUNCTION public.application_form_requirement_keep_started_version();