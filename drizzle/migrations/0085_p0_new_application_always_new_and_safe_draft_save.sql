-- P0 (2026-12-04): "New Application" overwrote an existing draft.
-- 1) create_application_draft: a pre-licence request is always a new record. The branch that
--    returned an open application of the same registration is replaced by a one-time-token
--    repeat check (double click / retry only).
-- 2) application_draft_save: merges instead of replacing, and never changes classification
--    or regulator of an already classified application.
-- No rows are changed. Grants are unchanged (CREATE OR REPLACE keeps them).
-- Rollback: re-apply .lovable/reviews/e4-b2/sql/p0-pre-change-create_application_draft.sql and
--           .lovable/reviews/e4-b2/sql/p0-pre-change-application_draft_save.sql (no grant changes).

DO $mig$
DECLARE
  v_def text := pg_get_functiondef('public.create_application_draft(text,jsonb,uuid)'::regprocedure);
  v_new text;
  v_start int;
  v_end int;
  v_start_marker text := '-- Resume ONLY an application that is still open for editing.';
  v_end_marker text := E'IF FOUND THEN\n        RETURN v_application;\n      END IF;';
  v_decl text := E'  v_regulator uuid := _regulator_id;\n';
  v_replacement text := $r$-- A new application is always a new record with its own reference number.
      -- An open application of the same registration is never handed back here: it
      -- is continued only by opening it explicitly. A repeated request that carries
      -- the same one-time token (double click, retry) returns what that token created.
      IF v_token IS NOT NULL THEN
        PERFORM pg_advisory_xact_lock(hashtextextended('application_create:' || v_uid::text, 0));
        SELECT a.* INTO v_application
          FROM public.applications a
         WHERE a.applicant_id = v_uid
           AND a.data->>'client_request_id' = v_token
         ORDER BY a.created_at
         LIMIT 1;
        IF FOUND THEN
          RETURN v_application;
        END IF;
      END IF;$r$;
BEGIN
  IF strpos(v_def, 'v_token') > 0 THEN
    RAISE NOTICE 'create_application_draft already patched';
    RETURN;
  END IF;
  v_start := strpos(v_def, v_start_marker);
  v_end := strpos(v_def, v_end_marker);
  IF v_start = 0 OR v_end = 0 OR v_end < v_start OR strpos(v_def, v_decl) = 0 THEN
    RAISE EXCEPTION 'create_application_draft: expected text not found; nothing changed';
  END IF;
  v_new := substr(v_def, 1, v_start - 1) || v_replacement || substr(v_def, v_end + length(v_end_marker));
  v_new := replace(v_new, v_decl,
    v_decl || E'  v_token text := NULLIF(left(btrim(COALESCE(_data->>''client_request_id'','''')), 100), '''');\n');
  EXECUTE v_new;
END
$mig$;

CREATE OR REPLACE FUNCTION public.application_draft_save(_application_id uuid, _data jsonb, _license_type text DEFAULT NULL::text, _regulator_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_app public.applications;
  v_key text;
  v_classified boolean := false;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED: You must be signed in to save an application.'
      USING ERRCODE = '42501';
  END IF;

  -- Row lock: two saves of the same application (two tabs, autosave) are applied one after the other.
  SELECT * INTO v_app FROM public.applications WHERE id = _application_id FOR UPDATE;
  IF v_app.id IS NULL THEN
    RAISE EXCEPTION 'APPLICATION_NOT_FOUND: Application % does not exist.', _application_id
      USING ERRCODE = 'P0002';
  END IF;

  IF NOT (
    public.is_super_admin(v_uid)
    OR v_app.applicant_id = v_uid
    OR public.has_permission(v_uid, 'application_management', 'edit')
    OR EXISTS (
      SELECT 1 FROM public.entity_user_memberships m
       WHERE (m.user_id = v_uid AND m.status = 'APPROVED'
         AND m.entity_id = v_app.entity_id) AND public.entity_membership_current(m.status, m.effective_from, m.effective_to)
    )
  ) THEN
    RAISE EXCEPTION 'APPLICATION_EDIT_FORBIDDEN: You do not have permission to edit this application.'
      USING ERRCODE = '42501';
  END IF;

  IF NOT public.is_super_admin(v_uid)
     AND NOT public.has_permission(v_uid, 'application_management', 'edit')
     AND NOT public.application_applicant_can_edit(_application_id) THEN
    IF v_app.status IN ('in_progress','submitted') AND v_app.submitted_at IS NOT NULL THEN
      RAISE EXCEPTION 'APPLICATION_UNDER_REVIEW: This application is under regulator review and cannot be edited.'
        USING ERRCODE = '42501';
    END IF;
    RAISE EXCEPTION 'APPLICATION_NOT_EDITABLE: This application is not currently open for editing.'
      USING ERRCODE = '42501';
  END IF;

  IF _data IS NOT NULL AND jsonb_typeof(_data) = 'object'
     AND v_app.data IS NOT NULL AND jsonb_typeof(v_app.data) = 'object' THEN
    -- Server-owned keys survive a browser save: the pinned form list (initial
    -- licensing only, once the server has resolved it) and the pre-RFI status.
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

    -- Classification of an already classified application is changed only by
    -- application_classification_update (validates the choice, archives answers).
    -- A save therefore keeps the stored sector / sub-sector / category.
    v_classified := NULLIF(v_app.data->>'sector_id','') IS NOT NULL;
    IF v_classified THEN
      FOREACH v_key IN ARRAY ARRAY['sector_id','sub_sector_id','category_id',
                                   'sector_name','sub_sector_name','category_name'] LOOP
        IF v_app.data ? v_key THEN
          _data := _data || jsonb_build_object(v_key, v_app.data->v_key);
        ELSE
          _data := _data - v_key;
        END IF;
      END LOOP;
    END IF;

    -- Answers are merged per form: a save can add or replace a form's answers but
    -- can never remove another form's answers, pinned versions or archived answers.
    FOREACH v_key IN ARRAY ARRAY['forms_data','form_version_ids','retired_forms_data'] LOOP
      IF jsonb_typeof(v_app.data->v_key) = 'object' THEN
        IF jsonb_typeof(_data->v_key) = 'object' THEN
          _data := _data || jsonb_build_object(v_key, (v_app.data->v_key) || (_data->v_key));
        ELSE
          _data := _data || jsonb_build_object(v_key, v_app.data->v_key);
        END IF;
      END IF;
    END LOOP;

    -- Everything else the save does not mention stays as stored.
    _data := v_app.data || _data;
  END IF;

  UPDATE public.applications
     SET data = COALESCE(_data, data),
         license_type = COALESCE(NULLIF(trim(COALESCE(_license_type, '')), ''), license_type),
         regulator_id = CASE
                          WHEN v_classified AND regulator_id IS NOT NULL THEN regulator_id
                          ELSE COALESCE(_regulator_id, regulator_id)
                        END,
         updated_at = now()
   WHERE id = _application_id;

  RETURN jsonb_build_object('success', true, 'application_id', _application_id);
END;
$function$;