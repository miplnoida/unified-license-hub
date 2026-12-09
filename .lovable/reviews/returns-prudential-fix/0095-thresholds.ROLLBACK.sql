-- Rollback for drizzle migration 0095_prudential_threshold_versioning_maker_checker.
-- Restores the previous save and publish routines, the edit auto-versioning trigger and the previous table rights.
-- The last_changed_by column is kept.

-- previous definition from supabase/migrations/20260820154835_cbb56456-b46c-446b-ba48-cab9c971ba7b.sql
CREATE OR REPLACE FUNCTION public.prudential_threshold_save(_payload jsonb, _threshold_id uuid DEFAULT NULL, _reason text DEFAULT NULL)
RETURNS public.prudential_thresholds LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $fn$
DECLARE v_before public.prudential_thresholds; v_after public.prudential_thresholds;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');
  IF _threshold_id IS NOT NULL THEN
    SELECT * INTO v_before FROM public.prudential_thresholds WHERE id = _threshold_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'threshold % not found', _threshold_id USING ERRCODE='P0002'; END IF;
    UPDATE public.prudential_thresholds t
    SET return_config_id = COALESCE((_payload->>'return_config_id')::uuid, t.return_config_id),
        metric_key = COALESCE(_payload->>'metric_key', t.metric_key),
        label = COALESCE(_payload->>'label', t.label),
        comparator = COALESCE(_payload->>'comparator', t.comparator),
        warn_value = COALESCE((_payload->>'warn_value')::numeric, t.warn_value),
        breach_value = COALESCE((_payload->>'breach_value')::numeric, t.breach_value),
        upper_value = COALESCE((_payload->>'upper_value')::numeric, t.upper_value),
        unit = COALESCE(_payload->>'unit', t.unit),
        is_active = COALESCE((_payload->>'is_active')::boolean, t.is_active),
        effective_from = COALESCE((_payload->>'effective_from')::date, t.effective_from),
        effective_to = COALESCE((_payload->>'effective_to')::date, t.effective_to),
        sector_id = COALESCE((_payload->>'sector_id')::uuid, t.sector_id),
        return_type_id = COALESCE((_payload->>'return_type_id')::uuid, t.return_type_id),
        taxonomy_code = COALESCE(_payload->>'taxonomy_code', t.taxonomy_code),
        updated_at = now()
    WHERE t.id = _threshold_id RETURNING * INTO v_after;
  ELSE
    INSERT INTO public.prudential_thresholds(return_config_id, metric_key, label, comparator, warn_value, breach_value,
      upper_value, unit, is_active, effective_from, effective_to, sector_id, return_type_id, taxonomy_code)
    VALUES ((_payload->>'return_config_id')::uuid, _payload->>'metric_key', _payload->>'label',
      _payload->>'comparator', (_payload->>'warn_value')::numeric, (_payload->>'breach_value')::numeric,
      (_payload->>'upper_value')::numeric, _payload->>'unit', COALESCE((_payload->>'is_active')::boolean, true),
      (_payload->>'effective_from')::date, (_payload->>'effective_to')::date, (_payload->>'sector_id')::uuid,
      (_payload->>'return_type_id')::uuid, _payload->>'taxonomy_code')
    RETURNING * INTO v_after;
  END IF;
  PERFORM public.prudential_audit_event('prudential_threshold_saved','prudential_threshold',v_after.id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('config','threshold'), _reason,
    CASE WHEN _threshold_id IS NULL THEN 'CREATE'::public.compliance_audit_action ELSE 'UPDATE'::public.compliance_audit_action END);
  RETURN v_after;
END; $fn$;

-- previous definition from supabase/migrations/20260831043714_4f900424-fad2-44b5-9aaa-f68d944c801a.sql
CREATE OR REPLACE FUNCTION public.publish_prudential_threshold(_threshold_id uuid, _effective_from date DEFAULT CURRENT_DATE)
 RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _next integer; _row public.prudential_thresholds;
BEGIN
  IF NOT public.can_manage_prudential_config(auth.uid()) THEN RAISE EXCEPTION 'Not authorised to manage prudential configuration'; END IF;
  PERFORM set_config('app.version_maintenance','on',true);
  UPDATE public.prudential_threshold_versions SET effective_to = _effective_from - 1
    WHERE threshold_id = _threshold_id AND effective_to IS NULL;
  SELECT COALESCE(MAX(version),0)+1 INTO _next FROM public.prudential_threshold_versions WHERE threshold_id = _threshold_id;
  SELECT * INTO _row FROM public.prudential_thresholds WHERE id = _threshold_id;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'Threshold not found'; END IF;
  INSERT INTO public.prudential_threshold_versions(threshold_id, version, warn_value, breach_value, upper_value, comparator, unit, effective_from, published_by)
    VALUES (_threshold_id, _next, _row.warn_value, _row.breach_value, _row.upper_value, _row.comparator, _row.unit, _effective_from, auth.uid());
  UPDATE public.prudential_thresholds SET current_version = _next, effective_from = _effective_from, updated_at = now() WHERE id = _threshold_id;
  PERFORM set_config('app.version_maintenance','off',true);
  PERFORM public.prudential_audit_event('THRESHOLD_PUBLISHED','prudential_thresholds',_threshold_id,
    NULL, to_jsonb(_row), jsonb_build_object('event','THRESHOLD_PUBLISHED','version',_next), 'Threshold published',
    'UPDATE'::public.compliance_audit_action);
  RETURN _next;
END $function$;

CREATE TRIGGER prudential_threshold_autoversion_upd
AFTER UPDATE OF warn_value, breach_value, upper_value, comparator, unit ON public.prudential_thresholds
FOR EACH ROW
WHEN (
  NEW.warn_value IS DISTINCT FROM OLD.warn_value
  OR NEW.breach_value IS DISTINCT FROM OLD.breach_value
  OR NEW.upper_value IS DISTINCT FROM OLD.upper_value
  OR NEW.comparator IS DISTINCT FROM OLD.comparator
  OR NEW.unit IS DISTINCT FROM OLD.unit
)
EXECUTE FUNCTION public.trg_prudential_threshold_autoversion();
CREATE POLICY prudential_threshold_versions_write ON public.prudential_threshold_versions AS PERMISSIVE FOR ALL TO authenticated USING (can_manage_prudential_config(auth.uid())) WITH CHECK (can_manage_prudential_config(auth.uid()));
CREATE POLICY prudential_thresholds_write ON public.prudential_thresholds AS PERMISSIVE FOR ALL TO authenticated USING (can_manage_prudential_config(auth.uid())) WITH CHECK (can_manage_prudential_config(auth.uid()));
GRANT INSERT, UPDATE, DELETE ON public.prudential_thresholds TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.prudential_threshold_versions TO authenticated;
