-- Prudential thresholds: versioning and maker-checker (PRU-14, PRU-29), 2026-12-08.
-- No existing threshold or version is changed. Rollback: .lovable/reviews/returns-prudential-fix/0095-thresholds.ROLLBACK.sql
--
-- PRU-14  Editing a threshold created a new version immediately, dated from the threshold's original start,
--         so past periods were re-judged with new limits. Edits no longer create versions; a version is created
--         only by publishing, with an effective date that cannot be in the past.
-- PRU-29  There was no second person: the editor's change took effect at once. Now the person who last changed a
--         threshold cannot publish it, new thresholds start inactive until published, optional values can be
--         cleared, and direct table writes (including deletes that skipped the audit) are refused.

ALTER TABLE public.prudential_thresholds ADD COLUMN IF NOT EXISTS last_changed_by uuid;

-- Edits wait for publication; only creation still records the first (inactive) version.
DROP TRIGGER IF EXISTS prudential_threshold_autoversion_upd ON public.prudential_thresholds;

-- Writes go only through the governed routines (all owner-rights).
DROP POLICY IF EXISTS prudential_thresholds_write ON public.prudential_thresholds;
DROP POLICY IF EXISTS prudential_threshold_versions_write ON public.prudential_threshold_versions;
REVOKE INSERT, UPDATE, DELETE ON public.prudential_thresholds FROM authenticated, anon;
REVOKE INSERT, UPDATE, DELETE ON public.prudential_threshold_versions FROM authenticated, anon;

-- PRU-29: optional values can be cleared (a sector threshold can return to global); comparator rules checked; the editor is recorded so a different person must publish.
-- (based on supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql)
CREATE OR REPLACE FUNCTION public.prudential_threshold_save(_payload jsonb, _threshold_id uuid DEFAULT NULL, _reason text DEFAULT NULL)
RETURNS public.prudential_thresholds LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_before public.prudential_thresholds; v_after public.prudential_thresholds;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');
  IF _payload ? 'comparator' AND (_payload->>'comparator') NOT IN ('>=','<=','>','<','=','between','outside') THEN
    RAISE EXCEPTION 'Unsupported comparator %', _payload->>'comparator' USING ERRCODE = '22023';
  END IF;
  IF COALESCE(_payload->>'comparator', '') IN ('between','outside') AND NULLIF(_payload->>'upper_value', '') IS NULL
     AND (_threshold_id IS NULL OR (SELECT upper_value FROM public.prudential_thresholds WHERE id = _threshold_id) IS NULL) THEN
    RAISE EXCEPTION 'A "%" threshold needs an upper value', _payload->>'comparator' USING ERRCODE = '22023';
  END IF;
  IF _threshold_id IS NOT NULL THEN
    SELECT * INTO v_before FROM public.prudential_thresholds WHERE id = _threshold_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'threshold % not found', _threshold_id USING ERRCODE='P0002'; END IF;
    UPDATE public.prudential_thresholds t
    SET return_config_id = COALESCE((_payload->>'return_config_id')::uuid, t.return_config_id),
        metric_key = COALESCE(_payload->>'metric_key', t.metric_key),
        label = COALESCE(_payload->>'label', t.label),
        comparator = COALESCE(_payload->>'comparator', t.comparator),
        warn_value = CASE WHEN _payload ? 'warn_value' THEN NULLIF(_payload->>'warn_value', '')::numeric ELSE t.warn_value END,
        breach_value = COALESCE((_payload->>'breach_value')::numeric, t.breach_value),
        upper_value = CASE WHEN _payload ? 'upper_value' THEN NULLIF(_payload->>'upper_value', '')::numeric ELSE t.upper_value END,
        unit = COALESCE(_payload->>'unit', t.unit),
        is_active = COALESCE((_payload->>'is_active')::boolean, t.is_active),
        effective_from = COALESCE((_payload->>'effective_from')::date, t.effective_from),
        effective_to = CASE WHEN _payload ? 'effective_to' THEN NULLIF(_payload->>'effective_to', '')::date ELSE t.effective_to END,
        sector_id = CASE WHEN _payload ? 'sector_id' THEN NULLIF(_payload->>'sector_id', '')::uuid ELSE t.sector_id END,
        return_type_id = CASE WHEN _payload ? 'return_type_id' THEN NULLIF(_payload->>'return_type_id', '')::uuid ELSE t.return_type_id END,
        taxonomy_code = COALESCE(_payload->>'taxonomy_code', t.taxonomy_code),
        last_changed_by = auth.uid(),
        updated_at = now()
    WHERE t.id = _threshold_id RETURNING * INTO v_after;
  ELSE
    INSERT INTO public.prudential_thresholds(return_config_id, metric_key, label, comparator, warn_value, breach_value,
      upper_value, unit, is_active, effective_from, effective_to, sector_id, return_type_id, taxonomy_code, last_changed_by)
    VALUES ((_payload->>'return_config_id')::uuid, _payload->>'metric_key', _payload->>'label',
      _payload->>'comparator', (_payload->>'warn_value')::numeric, (_payload->>'breach_value')::numeric,
      (_payload->>'upper_value')::numeric, _payload->>'unit', false,
      COALESCE(NULLIF(_payload->>'effective_from', '')::date, CURRENT_DATE), NULLIF(_payload->>'effective_to', '')::date,
      NULLIF(_payload->>'sector_id', '')::uuid,
      (_payload->>'return_type_id')::uuid, _payload->>'taxonomy_code', auth.uid())
    RETURNING * INTO v_after;
  END IF;
  PERFORM public.prudential_audit_event('prudential_threshold_saved','prudential_threshold',v_after.id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('config','threshold'), _reason,
    CASE WHEN _threshold_id IS NULL THEN 'CREATE'::public.compliance_audit_action ELSE 'UPDATE'::public.compliance_audit_action END);
  RETURN v_after;
END; $fn$;

-- PRU-29 / PRU-14: publication is the checker step (not the last editor), never backdated, and activates the threshold.
-- (based on supabase/migrations/20260831043714_4f900424-fad2-44b5-9aaa-f68d944c801a.sql)
CREATE OR REPLACE FUNCTION public.publish_prudential_threshold(_threshold_id uuid, _effective_from date DEFAULT CURRENT_DATE)
 RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _next integer; _row public.prudential_thresholds;
BEGIN
  IF NOT public.can_manage_prudential_config(auth.uid()) THEN RAISE EXCEPTION 'Not authorised to manage prudential configuration'; END IF;
  IF _effective_from < CURRENT_DATE THEN
    RAISE EXCEPTION 'A threshold version cannot take effect in the past' USING ERRCODE = '22023';
  END IF;
  IF (SELECT last_changed_by FROM public.prudential_thresholds WHERE id = _threshold_id) = auth.uid()
     AND NOT public.is_super_admin(auth.uid()) THEN
    RAISE EXCEPTION 'The person who last changed this threshold cannot publish it' USING ERRCODE = '42501';
  END IF;
  PERFORM set_config('app.version_maintenance','on',true);
  UPDATE public.prudential_threshold_versions SET effective_to = _effective_from - 1
    WHERE threshold_id = _threshold_id AND effective_to IS NULL;
  SELECT COALESCE(MAX(version),0)+1 INTO _next FROM public.prudential_threshold_versions WHERE threshold_id = _threshold_id;
  SELECT * INTO _row FROM public.prudential_thresholds WHERE id = _threshold_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'Threshold not found'; END IF;
  INSERT INTO public.prudential_threshold_versions(threshold_id, version, warn_value, breach_value, upper_value, comparator, unit, effective_from, published_by)
    VALUES (_threshold_id, _next, _row.warn_value, _row.breach_value, _row.upper_value, _row.comparator, _row.unit, _effective_from, auth.uid());
  UPDATE public.prudential_thresholds SET current_version = _next, is_active = true, updated_at = now() WHERE id = _threshold_id;
  PERFORM set_config('app.version_maintenance','off',true);
  PERFORM public.prudential_audit_event('THRESHOLD_PUBLISHED','prudential_thresholds',_threshold_id,
    NULL, to_jsonb(_row), jsonb_build_object('event','THRESHOLD_PUBLISHED','version',_next), 'Threshold published',
    'UPDATE'::public.compliance_audit_action);
  RETURN _next;
END $function$;

