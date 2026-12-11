-- Fix 9 of 12: prudential thresholds change only by publication (PRU-14, PRU-29).
-- No existing threshold or version row is changed by this migration.

-- ---------------------------------------------------------------- structure
ALTER TABLE public.prudential_thresholds
  ADD COLUMN IF NOT EXISTS legacy_fill jsonb;
COMMENT ON COLUMN public.prudential_thresholds.legacy_fill IS
  'Image of the threshold as it stood before its first publication under the publish-only rule; versions published before that rule keep resolving against it.';

ALTER TABLE public.prudential_threshold_versions
  ADD COLUMN IF NOT EXISTS sector_id uuid,
  ADD COLUMN IF NOT EXISTS return_type_id uuid,
  ADD COLUMN IF NOT EXISTS scope_recorded boolean NOT NULL DEFAULT false;

-- Unpublished work on a threshold: one row per threshold, staff only, written only by the routines below.
CREATE TABLE IF NOT EXISTS public.prudential_threshold_pending (
  threshold_id uuid PRIMARY KEY REFERENCES public.prudential_thresholds(id) ON DELETE CASCADE,
  action text NOT NULL CHECK (action IN ('create','change','rollback','restore','archive')),
  change jsonb,
  from_version integer,
  changed_by uuid,
  changed_at timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON public.prudential_threshold_pending FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.prudential_threshold_pending TO authenticated;
GRANT ALL ON public.prudential_threshold_pending TO service_role;
ALTER TABLE public.prudential_threshold_pending ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS prudential_threshold_pending_staff_read ON public.prudential_threshold_pending;
CREATE POLICY prudential_threshold_pending_staff_read ON public.prudential_threshold_pending
  FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()) OR public.is_internal_staff(auth.uid()));

-- ---------------------------------------------------------------- no direct writes, no automatic versions
DROP TRIGGER IF EXISTS prudential_threshold_autoversion_ins ON public.prudential_thresholds;
DROP TRIGGER IF EXISTS prudential_threshold_autoversion_upd ON public.prudential_thresholds;
DROP POLICY IF EXISTS prudential_thresholds_write ON public.prudential_thresholds;
DROP POLICY IF EXISTS prudential_threshold_versions_write ON public.prudential_threshold_versions;

CREATE OR REPLACE FUNCTION public.trg_prudential_threshold_client_write_guard()
RETURNS trigger
LANGUAGE plpgsql SET search_path TO 'public'
AS $fn$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    RAISE EXCEPTION 'prudential_threshold_via_routine_only' USING ERRCODE = '42501';
  END IF;
  RETURN COALESCE(NEW, OLD);
END $fn$;
DROP TRIGGER IF EXISTS trg_prudential_thresholds_client_write_guard ON public.prudential_thresholds;
CREATE TRIGGER trg_prudential_thresholds_client_write_guard
  BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_thresholds
  FOR EACH ROW EXECUTE FUNCTION public.trg_prudential_threshold_client_write_guard();
DROP TRIGGER IF EXISTS trg_prudential_threshold_versions_client_write_guard ON public.prudential_threshold_versions;
CREATE TRIGGER trg_prudential_threshold_versions_client_write_guard
  BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_threshold_versions
  FOR EACH ROW EXECUTE FUNCTION public.trg_prudential_threshold_client_write_guard();
DROP TRIGGER IF EXISTS trg_prudential_threshold_pending_client_write_guard ON public.prudential_threshold_pending;
CREATE TRIGGER trg_prudential_threshold_pending_client_write_guard
  BEFORE INSERT OR UPDATE OR DELETE ON public.prudential_threshold_pending
  FOR EACH ROW EXECUTE FUNCTION public.trg_prudential_threshold_client_write_guard();

-- ---------------------------------------------------------------- internal helpers
CREATE OR REPLACE FUNCTION public.prudential_threshold_value_check(_comparator text, _warn numeric, _breach numeric, _upper numeric)
RETURNS void
LANGUAGE plpgsql IMMUTABLE SET search_path TO 'public'
AS $fn$
BEGIN
  IF _comparator IS NULL OR _comparator NOT IN ('>=', '<=', 'between') THEN
    RAISE EXCEPTION 'INVALID_COMPARATOR: the comparator must be at least, at most or between' USING ERRCODE = '22023';
  END IF;
  IF _warn IS NULL AND _breach IS NULL THEN
    RAISE EXCEPTION 'VALUE_REQUIRED: give a warning value, a breach value or both' USING ERRCODE = '22023';
  END IF;
  IF _comparator = 'between' THEN
    IF _upper IS NULL THEN
      RAISE EXCEPTION 'UPPER_REQUIRED: a between threshold needs an upper value' USING ERRCODE = '22023';
    END IF;
    IF COALESCE(_warn, _upper - 1) >= _upper OR COALESCE(_breach, _upper - 1) >= _upper THEN
      RAISE EXCEPTION 'LOWER_NOT_BELOW_UPPER: the lower value must be below the upper value' USING ERRCODE = '22023';
    END IF;
    IF _warn IS NOT NULL AND _breach IS NOT NULL AND _breach > _warn THEN
      RAISE EXCEPTION 'BREACH_WARN_ORDER: for a between threshold the breach value cannot be above the warning value' USING ERRCODE = '22023';
    END IF;
  ELSIF _warn IS NOT NULL AND _breach IS NOT NULL THEN
    IF _comparator = '>=' AND _breach > _warn THEN
      RAISE EXCEPTION 'BREACH_WARN_ORDER: for an at-least threshold the breach value cannot be above the warning value' USING ERRCODE = '22023';
    END IF;
    IF _comparator = '<=' AND _breach < _warn THEN
      RAISE EXCEPTION 'BREACH_WARN_ORDER: for an at-most threshold the breach value cannot be below the warning value' USING ERRCODE = '22023';
    END IF;
  END IF;
END $fn$;

-- The editable content of a threshold as one document.
CREATE OR REPLACE FUNCTION public.prudential_threshold_image(_t public.prudential_thresholds)
RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path TO 'public'
AS $fn$
  SELECT jsonb_build_object(
    'label', _t.label, 'comparator', _t.comparator,
    'warn_value', _t.warn_value, 'breach_value', _t.breach_value, 'upper_value', _t.upper_value,
    'unit', _t.unit, 'effective_to', _t.effective_to,
    'sector_id', _t.sector_id, 'return_type_id', _t.return_type_id, 'taxonomy_code', _t.taxonomy_code);
$fn$;

-- Keeps only the editable keys the caller sent; a key sent empty or null clears the value.
CREATE OR REPLACE FUNCTION public.prudential_threshold_payload_normalise(_payload jsonb)
RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path TO 'public'
AS $fn$
DECLARE p jsonb := COALESCE(_payload, '{}'::jsonb); o jsonb := '{}'::jsonb; k text; v text;
BEGIN
  FOREACH k IN ARRAY ARRAY['label','comparator','unit','taxonomy_code'] LOOP
    IF p ? k THEN o := o || jsonb_build_object(k, NULLIF(btrim(p->>k), '')); END IF;
  END LOOP;
  FOREACH k IN ARRAY ARRAY['warn_value','breach_value','upper_value'] LOOP
    IF p ? k THEN v := NULLIF(btrim(p->>k), ''); o := o || jsonb_build_object(k, v::numeric); END IF;
  END LOOP;
  IF p ? 'effective_to' THEN o := o || jsonb_build_object('effective_to', NULLIF(btrim(p->>'effective_to'), '')::date); END IF;
  FOREACH k IN ARRAY ARRAY['sector_id','return_type_id'] LOOP
    IF p ? k THEN o := o || jsonb_build_object(k, NULLIF(btrim(p->>k), '')::uuid); END IF;
  END LOOP;
  RETURN o;
END $fn$;

-- The one resolution rule: what a threshold says on a given date. At most one row.
--  * a version published under the publish-only rule (scope_recorded) is used whole, with its own scope;
--  * a version published before it keeps today's resolution: empty values and the scope come from the
--    threshold as it stood before its first new publication (legacy_fill), or from the row while none exists;
--  * overlapping versions: latest effective_from, then highest version number.
CREATE OR REPLACE FUNCTION public.prudential_threshold_in_force(_threshold_id uuid, _as_of date)
RETURNS TABLE(threshold_id uuid, label text, comparator text, warn_value numeric, breach_value numeric,
              upper_value numeric, unit text, threshold_version integer, sector_id uuid, return_type_id uuid,
              version_effective_from date, version_number integer, resolved_from text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE
  t public.prudential_thresholds; v public.prudential_threshold_versions;
  l jsonb; v_first_new date;
BEGIN
  SELECT * INTO t FROM public.prudential_thresholds x WHERE x.id = _threshold_id AND x.is_active;
  IF NOT FOUND THEN RETURN; END IF;

  SELECT * INTO v FROM public.prudential_threshold_versions tv
   WHERE tv.threshold_id = t.id AND tv.effective_from <= _as_of
     AND (tv.effective_to IS NULL OR tv.effective_to >= _as_of)
   ORDER BY tv.effective_from DESC, tv.version DESC
   LIMIT 1;

  IF v.id IS NOT NULL AND v.scope_recorded THEN
    RETURN QUERY SELECT t.id, t.label, v.comparator, v.warn_value, v.breach_value, v.upper_value, v.unit,
                        v.version, v.sector_id, v.return_type_id, v.effective_from, v.version, 'version'::text;
    RETURN;
  END IF;

  -- everything below is the resolution used before the publish-only rule
  l := COALESCE(t.legacy_fill, public.prudential_threshold_image(t) || jsonb_build_object('current_version', t.current_version));
  IF t.effective_from > _as_of THEN RETURN; END IF;
  IF (l->>'effective_to') IS NOT NULL AND (l->>'effective_to')::date < _as_of THEN RETURN; END IF;

  IF v.id IS NOT NULL THEN
    RETURN QUERY SELECT t.id, COALESCE(l->>'label', t.label),
                        COALESCE(v.comparator, l->>'comparator'),
                        COALESCE(v.warn_value, (l->>'warn_value')::numeric),
                        COALESCE(v.breach_value, (l->>'breach_value')::numeric),
                        COALESCE(v.upper_value, (l->>'upper_value')::numeric),
                        COALESCE(v.unit, l->>'unit'),
                        v.version, (l->>'sector_id')::uuid, (l->>'return_type_id')::uuid,
                        v.effective_from, v.version, 'earlier_version'::text;
    RETURN;
  END IF;

  SELECT min(tv.effective_from) INTO v_first_new FROM public.prudential_threshold_versions tv
   WHERE tv.threshold_id = t.id AND tv.scope_recorded;
  IF v_first_new IS NULL OR (t.legacy_fill IS NOT NULL AND _as_of < v_first_new) THEN
    RETURN QUERY SELECT t.id, COALESCE(l->>'label', t.label), l->>'comparator',
                        (l->>'warn_value')::numeric, (l->>'breach_value')::numeric, (l->>'upper_value')::numeric,
                        l->>'unit', COALESCE((l->>'current_version')::integer, 1),
                        (l->>'sector_id')::uuid, (l->>'return_type_id')::uuid,
                        NULL::date, NULL::integer, 'threshold'::text;
  END IF;
  RETURN;
END $fn$;

CREATE OR REPLACE FUNCTION public.prudential_resolve_threshold(_metric_code text, _sector_id uuid, _as_of date)
 RETURNS TABLE(threshold_id uuid, label text, comparator text, warn_value numeric, breach_value numeric, unit text, threshold_version integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT f.threshold_id, f.label, f.comparator, f.warn_value, f.breach_value, f.unit, f.threshold_version
    FROM public.prudential_thresholds t
   CROSS JOIN LATERAL public.prudential_threshold_in_force(t.id, _as_of) f
   WHERE t.is_active
     AND t.metric_key = _metric_code
     AND (f.sector_id IS NULL OR f.sector_id = _sector_id)
   ORDER BY (f.sector_id IS NULL), f.version_effective_from DESC NULLS LAST, f.version_number DESC NULLS LAST, t.id
   LIMIT 1;
$function$;

-- Thresholds of one return configuration as they stand on a date, in the table's shape (trusted backend only).
CREATE OR REPLACE FUNCTION public.prudential_thresholds_published_as_of(_return_config_id uuid, _as_of date DEFAULT NULL::date)
RETURNS SETOF public.prudential_thresholds
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE t public.prudential_thresholds; f record; v_as_of date := COALESCE(_as_of, public.returns_local_today());
BEGIN
  FOR t IN SELECT * FROM public.prudential_thresholds x
            WHERE x.return_config_id = _return_config_id AND x.is_active LOOP
    IF NOT EXISTS (SELECT 1 FROM public.prudential_threshold_versions tv
                    WHERE tv.threshold_id = t.id AND tv.scope_recorded) THEN
      RETURN NEXT t;   -- never published under the publish-only rule: unchanged behaviour
      CONTINUE;
    END IF;
    SELECT * INTO f FROM public.prudential_threshold_in_force(t.id, v_as_of);
    IF NOT FOUND THEN CONTINUE; END IF;
    t.comparator := f.comparator; t.warn_value := f.warn_value; t.breach_value := f.breach_value;
    t.upper_value := f.upper_value; t.unit := f.unit; t.current_version := f.threshold_version;
    t.sector_id := f.sector_id; t.return_type_id := f.return_type_id;
    RETURN NEXT t;
  END LOOP;
  RETURN;
END $fn$;

REVOKE ALL ON FUNCTION public.prudential_threshold_value_check(text, numeric, numeric, numeric) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_threshold_image(public.prudential_thresholds) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_threshold_payload_normalise(jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_threshold_in_force(uuid, date) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prudential_thresholds_published_as_of(uuid, date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prudential_threshold_value_check(text, numeric, numeric, numeric) TO service_role;
GRANT EXECUTE ON FUNCTION public.prudential_threshold_image(public.prudential_thresholds) TO service_role;
GRANT EXECUTE ON FUNCTION public.prudential_threshold_payload_normalise(jsonb) TO service_role;
GRANT EXECUTE ON FUNCTION public.prudential_threshold_in_force(uuid, date) TO service_role;
GRANT EXECUTE ON FUNCTION public.prudential_thresholds_published_as_of(uuid, date) TO service_role;

-- ---------------------------------------------------------------- save: never publishes
CREATE OR REPLACE FUNCTION public.prudential_threshold_save(_payload jsonb, _threshold_id uuid DEFAULT NULL::uuid, _reason text DEFAULT NULL::text)
 RETURNS prudential_thresholds
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  p jsonb := COALESCE(_payload, '{}'::jsonb);
  n jsonb := public.prudential_threshold_payload_normalise(_payload);
  t public.prudential_thresholds; v_after public.prudential_thresholds;
  pend public.prudential_threshold_pending;
  v_base jsonb; v_merged jsonb; v_action text;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');

  -- a new threshold: stored inactive, waiting for its first publication
  IF _threshold_id IS NULL THEN
    IF NULLIF(btrim(p->>'metric_key'), '') IS NULL OR NULLIF(btrim(p->>'label'), '') IS NULL THEN
      RAISE EXCEPTION 'VALUE_REQUIRED: metric key and label are required' USING ERRCODE = '22023';
    END IF;
    PERFORM public.prudential_threshold_value_check(n->>'comparator', (n->>'warn_value')::numeric,
              (n->>'breach_value')::numeric, (n->>'upper_value')::numeric);
    INSERT INTO public.prudential_thresholds(return_config_id, metric_key, label, comparator, warn_value, breach_value,
      upper_value, unit, is_active, effective_from, effective_to, sector_id, return_type_id, taxonomy_code)
    VALUES (NULLIF(btrim(p->>'return_config_id'), '')::uuid, btrim(p->>'metric_key'), n->>'label', n->>'comparator',
      (n->>'warn_value')::numeric, (n->>'breach_value')::numeric, (n->>'upper_value')::numeric, n->>'unit',
      false, public.returns_local_today(), (n->>'effective_to')::date, (n->>'sector_id')::uuid,
      (n->>'return_type_id')::uuid, n->>'taxonomy_code')
    RETURNING * INTO v_after;
    INSERT INTO public.prudential_threshold_pending(threshold_id, action, changed_by) VALUES (v_after.id, 'create', v_uid);
    PERFORM public.prudential_audit_event('prudential_threshold_saved','prudential_threshold',v_after.id,
      NULL, to_jsonb(v_after), jsonb_build_object('config','threshold','published',false), _reason,
      'CREATE'::public.compliance_audit_action);
    RETURN v_after;
  END IF;

  SELECT * INTO t FROM public.prudential_thresholds WHERE id = _threshold_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'threshold % not found', _threshold_id USING ERRCODE='P0002'; END IF;
  SELECT * INTO pend FROM public.prudential_threshold_pending WHERE threshold_id = _threshold_id;

  -- never published: the stored values are the working copy
  IF pend.action = 'create' THEN
    v_merged := public.prudential_threshold_image(t) || n;
    PERFORM public.prudential_threshold_value_check(v_merged->>'comparator', (v_merged->>'warn_value')::numeric,
              (v_merged->>'breach_value')::numeric, (v_merged->>'upper_value')::numeric);
    IF (v_merged->>'label') IS NULL THEN
      RAISE EXCEPTION 'VALUE_REQUIRED: the label is required' USING ERRCODE = '22023';
    END IF;
    UPDATE public.prudential_thresholds x
       SET return_config_id = CASE WHEN p ? 'return_config_id' THEN NULLIF(btrim(p->>'return_config_id'), '')::uuid ELSE x.return_config_id END,
           metric_key = COALESCE(NULLIF(btrim(p->>'metric_key'), ''), x.metric_key),
           label = v_merged->>'label', comparator = v_merged->>'comparator',
           warn_value = (v_merged->>'warn_value')::numeric, breach_value = (v_merged->>'breach_value')::numeric,
           upper_value = (v_merged->>'upper_value')::numeric, unit = v_merged->>'unit',
           effective_to = (v_merged->>'effective_to')::date, sector_id = (v_merged->>'sector_id')::uuid,
           return_type_id = (v_merged->>'return_type_id')::uuid, taxonomy_code = v_merged->>'taxonomy_code',
           updated_at = now()
     WHERE x.id = _threshold_id RETURNING * INTO v_after;
    UPDATE public.prudential_threshold_pending SET changed_by = v_uid, changed_at = now() WHERE threshold_id = _threshold_id;
    PERFORM public.prudential_audit_event('prudential_threshold_saved','prudential_threshold',_threshold_id,
      to_jsonb(t), to_jsonb(v_after), jsonb_build_object('config','threshold','published',false), _reason,
      'UPDATE'::public.compliance_audit_action);
    RETURN v_after;
  END IF;

  -- published (or in use from before publication existed): the change waits for publication
  IF p ? 'metric_key' AND NULLIF(btrim(p->>'metric_key'), '') IS DISTINCT FROM t.metric_key THEN
    RAISE EXCEPTION 'IDENTITY_LOCKED: the metric key of a threshold in use cannot change; create a new threshold instead' USING ERRCODE = '55000';
  END IF;
  IF p ? 'return_config_id' AND NULLIF(btrim(p->>'return_config_id'), '')::uuid IS DISTINCT FROM t.return_config_id THEN
    RAISE EXCEPTION 'IDENTITY_LOCKED: the return configuration of a threshold in use cannot change; create a new threshold instead' USING ERRCODE = '55000';
  END IF;

  v_base := CASE WHEN pend.action IN ('change','rollback','restore') AND pend.change IS NOT NULL
                 THEN pend.change ELSE public.prudential_threshold_image(t) END;
  v_merged := v_base || n;
  IF (v_merged->>'label') IS NULL THEN
    RAISE EXCEPTION 'VALUE_REQUIRED: the label is required' USING ERRCODE = '22023';
  END IF;
  PERFORM public.prudential_threshold_value_check(v_merged->>'comparator', (v_merged->>'warn_value')::numeric,
            (v_merged->>'breach_value')::numeric, (v_merged->>'upper_value')::numeric);

  IF pend.action = 'restore' THEN
    v_action := 'restore';
  ELSIF v_merged = public.prudential_threshold_image(t) THEN
    v_action := NULL;   -- nothing differs from what is published: any waiting change or archive request is withdrawn
  ELSE
    v_action := 'change';
  END IF;

  IF v_action IS NULL THEN
    DELETE FROM public.prudential_threshold_pending WHERE threshold_id = _threshold_id;
  ELSE
    INSERT INTO public.prudential_threshold_pending(threshold_id, action, change, changed_by, changed_at)
    VALUES (_threshold_id, v_action, v_merged, v_uid, now())
    ON CONFLICT (threshold_id) DO UPDATE
      SET action = EXCLUDED.action, change = EXCLUDED.change, from_version = NULL,
          changed_by = EXCLUDED.changed_by, changed_at = EXCLUDED.changed_at;
  END IF;

  PERFORM public.prudential_audit_event('prudential_threshold_saved','prudential_threshold',_threshold_id,
    public.prudential_threshold_image(t), v_merged,
    jsonb_build_object('config','threshold','published',false,'waiting_action',COALESCE(v_action,'withdrawn'),
                       'previous_waiting_action', pend.action), _reason,
    'UPDATE'::public.compliance_audit_action);
  RETURN t;
END; $function$;

-- ---------------------------------------------------------------- publish: the only way anything takes effect
CREATE OR REPLACE FUNCTION public.publish_prudential_threshold(_threshold_id uuid, _effective_from date DEFAULT CURRENT_DATE)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_today date := public.returns_local_today();
  v_date date := COALESCE(_effective_from, public.returns_local_today());
  t public.prudential_thresholds; pend public.prudential_threshold_pending;
  v_action text; v_changer uuid; v_has_versions boolean; v_latest date; v_next integer;
  v_new jsonb; v_end date; v_fill jsonb;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');
  SELECT * INTO t FROM public.prudential_thresholds WHERE id = _threshold_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Threshold not found' USING ERRCODE = 'P0002'; END IF;
  SELECT * INTO pend FROM public.prudential_threshold_pending WHERE threshold_id = _threshold_id;
  SELECT EXISTS (SELECT 1 FROM public.prudential_threshold_versions WHERE threshold_id = _threshold_id) INTO v_has_versions;

  v_action := pend.action;
  IF v_action IS NULL THEN
    IF v_has_versions THEN
      RAISE EXCEPTION 'NOTHING_TO_PUBLISH: this threshold has no unpublished change' USING ERRCODE = '55000';
    END IF;
    v_action := 'initial';   -- in use from before versions existed: its current values are published once
  END IF;

  -- the person who made the change cannot publish it (no exemption)
  v_changer := pend.changed_by;
  IF v_changer IS NULL THEN
    SELECT l.user_id INTO v_changer FROM public.audit_logs l
     WHERE l.entity_type IN ('prudential_threshold','prudential_thresholds') AND l.entity_id = _threshold_id::text
       AND l.user_id IS NOT NULL
     ORDER BY l.created_at DESC LIMIT 1;
  END IF;
  IF v_changer IS NOT NULL AND v_changer = v_uid THEN
    RAISE EXCEPTION 'SAME_PERSON: the person who last changed this threshold cannot publish it; another person with the configuration permission must' USING ERRCODE = '42501';
  END IF;

  IF v_date < v_today THEN
    RAISE EXCEPTION 'EFFECTIVE_DATE_IN_PAST: the effective date cannot be before today (%)', v_today USING ERRCODE = '22023';
  END IF;
  SELECT max(effective_from) INTO v_latest FROM public.prudential_threshold_versions WHERE threshold_id = _threshold_id;
  IF v_latest IS NOT NULL AND v_date < v_latest THEN
    RAISE EXCEPTION 'EFFECTIVE_DATE_BEFORE_LATEST_VERSION: the effective date cannot be before the latest published version (%)', v_latest USING ERRCODE = '22023';
  END IF;

  PERFORM set_config('app.version_maintenance','on',true);

  -- archive: no new version; the threshold and its open versions end on the chosen date
  IF v_action = 'archive' THEN
    UPDATE public.prudential_threshold_versions SET effective_to = v_date
     WHERE threshold_id = _threshold_id AND (effective_to IS NULL OR effective_to > v_date);
    UPDATE public.prudential_thresholds
       SET effective_to = v_date, is_active = (v_date > v_today), updated_at = now()
     WHERE id = _threshold_id;
    DELETE FROM public.prudential_threshold_pending WHERE threshold_id = _threshold_id;
    PERFORM set_config('app.version_maintenance','off',true);
    PERFORM public.prudential_audit_event('THRESHOLD_ARCHIVED','prudential_thresholds',_threshold_id,
      to_jsonb(t), NULL,
      jsonb_build_object('event','THRESHOLD_ARCHIVED','requested_by',v_changer,'confirmed_by',v_uid,'effective_date',v_date),
      'Threshold archive confirmed', 'UPDATE'::public.compliance_audit_action);
    RETURN t.current_version;
  END IF;

  v_new := CASE WHEN v_action IN ('change','rollback','restore') AND pend.change IS NOT NULL
                THEN pend.change ELSE public.prudential_threshold_image(t) END;
  PERFORM public.prudential_threshold_value_check(v_new->>'comparator', (v_new->>'warn_value')::numeric,
            (v_new->>'breach_value')::numeric, (v_new->>'upper_value')::numeric);
  v_end := CASE WHEN v_action = 'restore' AND pend.change IS NULL THEN NULL ELSE (v_new->>'effective_to')::date END;
  IF v_action = 'restore' AND v_end IS NOT NULL AND v_end = t.effective_to THEN v_end := NULL; END IF;
  IF v_end IS NOT NULL AND v_end < v_date THEN
    RAISE EXCEPTION 'END_DATE_BEFORE_EFFECTIVE_DATE: the end date (%) is before the effective date', v_end USING ERRCODE = '22023';
  END IF;

  -- first publication under this rule of a threshold that was already in use: keep its image for earlier versions
  v_fill := t.legacy_fill;
  IF v_fill IS NULL AND v_action <> 'create'
     AND NOT EXISTS (SELECT 1 FROM public.prudential_threshold_versions WHERE threshold_id = _threshold_id AND scope_recorded) THEN
    v_fill := public.prudential_threshold_image(t) || jsonb_build_object('current_version', t.current_version);
  END IF;

  UPDATE public.prudential_threshold_versions SET effective_to = v_date - 1
   WHERE threshold_id = _threshold_id AND (effective_to IS NULL OR effective_to >= v_date);
  SELECT COALESCE(MAX(version),0)+1 INTO v_next FROM public.prudential_threshold_versions WHERE threshold_id = _threshold_id;
  INSERT INTO public.prudential_threshold_versions(threshold_id, version, warn_value, breach_value, upper_value, comparator,
    unit, effective_from, effective_to, published_by, sector_id, return_type_id, scope_recorded)
  VALUES (_threshold_id, v_next, (v_new->>'warn_value')::numeric, (v_new->>'breach_value')::numeric,
    (v_new->>'upper_value')::numeric, v_new->>'comparator', v_new->>'unit', v_date, v_end, v_uid,
    (v_new->>'sector_id')::uuid, (v_new->>'return_type_id')::uuid, true);

  UPDATE public.prudential_thresholds
     SET label = v_new->>'label', comparator = v_new->>'comparator',
         warn_value = (v_new->>'warn_value')::numeric, breach_value = (v_new->>'breach_value')::numeric,
         upper_value = (v_new->>'upper_value')::numeric, unit = v_new->>'unit',
         sector_id = (v_new->>'sector_id')::uuid, return_type_id = (v_new->>'return_type_id')::uuid,
         taxonomy_code = v_new->>'taxonomy_code',
         effective_to = v_end, is_active = true, current_version = v_next,
         effective_from = CASE WHEN v_action = 'create' THEN v_date ELSE effective_from END,
         legacy_fill = v_fill, updated_at = now()
   WHERE id = _threshold_id;
  DELETE FROM public.prudential_threshold_pending WHERE threshold_id = _threshold_id;
  PERFORM set_config('app.version_maintenance','off',true);

  PERFORM public.prudential_audit_event('THRESHOLD_PUBLISHED','prudential_thresholds',_threshold_id,
    public.prudential_threshold_image(t), v_new,
    jsonb_build_object('event','THRESHOLD_PUBLISHED','version',v_next,'kind',v_action,'changed_by',v_changer,
                       'published_by',v_uid,'effective_date',v_date),
    'Threshold published', 'UPDATE'::public.compliance_audit_action);
  RETURN v_next;
END $function$;

-- ---------------------------------------------------------------- rollback, restore, archive: prepare only
CREATE OR REPLACE FUNCTION public.rollback_prudential_threshold(_threshold_id uuid, _to_version integer)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _snap public.prudential_threshold_versions; t public.prudential_thresholds; v_change jsonb;
BEGIN
  IF NOT public.can_manage_prudential_config(auth.uid()) THEN RAISE EXCEPTION 'Not authorised to manage prudential configuration' USING ERRCODE = '42501'; END IF;
  SELECT * INTO t FROM public.prudential_thresholds WHERE id = _threshold_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Threshold not found' USING ERRCODE = 'P0002'; END IF;
  SELECT * INTO _snap FROM public.prudential_threshold_versions WHERE threshold_id=_threshold_id AND version=_to_version;
  IF _snap.id IS NULL THEN RAISE EXCEPTION 'Version % not found', _to_version USING ERRCODE = 'P0002'; END IF;
  v_change := public.prudential_threshold_image(t) || jsonb_build_object(
    'comparator', _snap.comparator, 'warn_value', _snap.warn_value, 'breach_value', _snap.breach_value,
    'upper_value', _snap.upper_value, 'unit', _snap.unit);
  IF _snap.scope_recorded THEN
    v_change := v_change || jsonb_build_object('sector_id', _snap.sector_id, 'return_type_id', _snap.return_type_id);
  END IF;
  INSERT INTO public.prudential_threshold_pending(threshold_id, action, change, from_version, changed_by, changed_at)
  VALUES (_threshold_id, 'rollback', v_change, _to_version, auth.uid(), now())
  ON CONFLICT (threshold_id) DO UPDATE
    SET action = 'rollback', change = EXCLUDED.change, from_version = EXCLUDED.from_version,
        changed_by = EXCLUDED.changed_by, changed_at = EXCLUDED.changed_at;
  PERFORM public.prudential_audit_event('THRESHOLD_ROLLBACK_PREPARED','prudential_thresholds',_threshold_id,
    public.prudential_threshold_image(t), v_change,
    jsonb_build_object('event','THRESHOLD_ROLLBACK_PREPARED','from_version',_to_version,'published',false),
    'Threshold rollback prepared; waits for publication by another person', 'UPDATE'::public.compliance_audit_action);
  RETURN _to_version;
END $function$;

CREATE OR REPLACE FUNCTION public.restore_prudential_threshold(_threshold_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE t public.prudential_thresholds; v_action text;
BEGIN
  IF NOT public.can_manage_prudential_config(auth.uid()) THEN RAISE EXCEPTION 'Not authorised to manage prudential configuration' USING ERRCODE = '42501'; END IF;
  SELECT * INTO t FROM public.prudential_thresholds WHERE id=_threshold_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Threshold not found' USING ERRCODE = 'P0002'; END IF;
  SELECT action INTO v_action FROM public.prudential_threshold_pending WHERE threshold_id = _threshold_id;
  IF v_action = 'create' THEN
    RAISE EXCEPTION 'NOT_ARCHIVED: this threshold has never been published; publish it instead' USING ERRCODE = '55000';
  END IF;
  IF t.is_active AND t.effective_to IS NULL THEN
    RAISE EXCEPTION 'NOT_ARCHIVED: this threshold is not archived' USING ERRCODE = '55000';
  END IF;
  INSERT INTO public.prudential_threshold_pending(threshold_id, action, change, changed_by, changed_at)
  VALUES (_threshold_id, 'restore', NULL, auth.uid(), now())
  ON CONFLICT (threshold_id) DO UPDATE
    SET action = 'restore', change = NULL, from_version = NULL, changed_by = EXCLUDED.changed_by, changed_at = EXCLUDED.changed_at;
  PERFORM public.prudential_audit_event('THRESHOLD_RESTORE_PREPARED','prudential_thresholds',_threshold_id,
    to_jsonb(t), NULL, jsonb_build_object('event','THRESHOLD_RESTORE_PREPARED','published',false),
    'Threshold restore prepared; waits for publication by another person', 'UPDATE'::public.compliance_audit_action);
END $function$;

CREATE OR REPLACE FUNCTION public.archive_prudential_threshold(_threshold_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE t public.prudential_thresholds; v_action text;
BEGIN
  IF NOT public.can_manage_prudential_config(auth.uid()) THEN RAISE EXCEPTION 'Not authorised to manage prudential configuration' USING ERRCODE = '42501'; END IF;
  SELECT * INTO t FROM public.prudential_thresholds WHERE id=_threshold_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Threshold not found' USING ERRCODE = 'P0002'; END IF;
  SELECT action INTO v_action FROM public.prudential_threshold_pending WHERE threshold_id = _threshold_id;
  IF v_action = 'create' OR NOT t.is_active THEN
    RAISE EXCEPTION 'NOT_ACTIVE: only a threshold in use can be archived' USING ERRCODE = '55000';
  END IF;
  INSERT INTO public.prudential_threshold_pending(threshold_id, action, change, changed_by, changed_at)
  VALUES (_threshold_id, 'archive', NULL, auth.uid(), now())
  ON CONFLICT (threshold_id) DO UPDATE
    SET action = 'archive', change = NULL, from_version = NULL, changed_by = EXCLUDED.changed_by, changed_at = EXCLUDED.changed_at;
  PERFORM public.prudential_audit_event('THRESHOLD_ARCHIVE_PREPARED','prudential_thresholds',_threshold_id,
    to_jsonb(t), NULL, jsonb_build_object('event','THRESHOLD_ARCHIVE_PREPARED','published',false),
    'Threshold archive requested; waits for confirmation by another person', 'UPDATE'::public.compliance_audit_action);
END $function$;

-- ---------------------------------------------------------------- delete: only what was never in use
CREATE OR REPLACE FUNCTION public.prudential_threshold_delete(_threshold_id uuid, _reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_before public.prudential_thresholds;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');
  PERFORM public.prudential_require_rationale(_reason, 5, 'reason');
  SELECT * INTO v_before FROM public.prudential_thresholds WHERE id = _threshold_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'threshold % not found', _threshold_id USING ERRCODE='P0002'; END IF;
  IF v_before.is_active
     OR EXISTS (SELECT 1 FROM public.prudential_threshold_versions WHERE threshold_id = _threshold_id) THEN
    RAISE EXCEPTION 'PUBLISHED_CANNOT_DELETE: a threshold that is or was in use cannot be deleted; archive it instead' USING ERRCODE = '55000';
  END IF;
  DELETE FROM public.prudential_thresholds WHERE id = _threshold_id;
  PERFORM public.prudential_audit_event('prudential_threshold_deleted','prudential_threshold',_threshold_id,
    to_jsonb(v_before), NULL, '{}'::jsonb, _reason, 'DELETE');
END; $function$;
