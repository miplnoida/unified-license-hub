-- P5 (D-ISO-19) - NOT APPLIED. Configuration saves check the permission but not the regulator.
-- Observed in the isolated QA draft: an administrator limited to one regulator saved a fee under another regulator through config_save (HTTP 200).
-- Change: config_save refuses a regulator-owned record (payload or stored row carries regulator_id) unless the caller is a
-- Super Administrator, holds the table's permission with scope for that regulator, or (permission without explicit scope) it is the caller's own regulator.
-- Records with no regulator (platform-wide) keep today's behaviour. config_retire / config_delete need the same guard in a follow-up.

CREATE OR REPLACE FUNCTION public.config_regulator_scope_ok(_table_name text, _payload jsonb, _id uuid)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $fn$
DECLARE
  r public.config_governed_tables;
  v_uid uuid := auth.uid();
  v_has_col boolean;
  v_new uuid; v_old uuid;
  v_action text; g jsonb; v_own uuid; v_target uuid;
BEGIN
  IF public.is_trusted_service_request() THEN RETURN true; END IF;
  IF v_uid IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(v_uid) THEN RETURN true; END IF;

  SELECT EXISTS (SELECT 1 FROM information_schema.columns
                  WHERE table_schema='public' AND table_name=_table_name AND column_name='regulator_id')
    INTO v_has_col;
  IF NOT v_has_col THEN RETURN true; END IF;

  SELECT * INTO r FROM public.config_governed_tables WHERE table_name = _table_name;
  IF NOT FOUND THEN RETURN false; END IF;

  v_new := NULLIF(_payload->>'regulator_id','')::uuid;
  IF _id IS NOT NULL THEN
    EXECUTE format('SELECT t.regulator_id FROM public.%I t WHERE t.id = $1', _table_name) USING _id INTO v_old;
  END IF;

  v_action := CASE WHEN _id IS NULL THEN r.required_create_action ELSE r.required_edit_action END;
  g := public.user_regulator_scope_for(v_uid, r.required_module_key, v_action);
  IF COALESCE((g->>'all')::boolean,false) THEN RETURN true; END IF;
  SELECT p.regulator_id INTO v_own FROM public.profiles p WHERE p.id = v_uid;

  FOREACH v_target IN ARRAY ARRAY[v_new, v_old] LOOP
    CONTINUE WHEN v_target IS NULL;
    IF EXISTS (SELECT 1 FROM jsonb_array_elements_text(COALESCE(g->'regulators','[]'::jsonb)) x WHERE x::uuid = v_target) THEN CONTINUE; END IF;
    IF COALESCE((g->>'unscoped')::boolean,false) AND v_own IS NOT NULL AND v_own = v_target THEN CONTINUE; END IF;
    RETURN false;
  END LOOP;
  RETURN true;
END $fn$;
REVOKE ALL ON FUNCTION public.config_regulator_scope_ok(text, jsonb, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.config_regulator_scope_ok(text, jsonb, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.config_save(_table_name text, _payload jsonb, _id uuid DEFAULT NULL::uuid, _reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  r public.config_governed_tables;
  v_uid uuid := auth.uid();
  v_action text := CASE WHEN _id IS NULL THEN 'CREATE' ELSE 'UPDATE' END;
  v_payload jsonb := coalesce(_payload, '{}'::jsonb);
  v_cols text[];
  v_old jsonb;
  v_new jsonb;
  v_id uuid;
  v_sql text;
  v_set text;
BEGIN
  SELECT * INTO r FROM public.config_governed_tables WHERE table_name = _table_name;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'config_table_not_governed: %', _table_name USING ERRCODE = '22023';
  END IF;

  IF NOT public.config_can_write(_table_name, v_action) THEN
    RAISE EXCEPTION 'not_authorised: % requires %.%',
      _table_name, r.required_module_key,
      CASE WHEN v_action = 'CREATE' THEN r.required_create_action ELSE r.required_edit_action END
      USING ERRCODE = '42501';
  END IF;

  -- P5: a regulator-owned record may only be saved for a regulator the caller may manage
  IF NOT public.config_regulator_scope_ok(_table_name, v_payload, _id) THEN
    RAISE EXCEPTION 'not_authorised: this record belongs to a regulator outside your scope'
      USING ERRCODE = '42501';
  END IF;

  -- restrict payload to real, mutable columns of the target table
  SELECT array_agg(c.column_name ORDER BY c.column_name) INTO v_cols
  FROM information_schema.columns c
  WHERE c.table_schema = 'public' AND c.table_name = _table_name
    AND c.is_generated = 'NEVER'
    AND NOT (c.column_name = ANY (r.immutable_columns))
    AND v_payload ? c.column_name;

  IF v_cols IS NULL OR array_length(v_cols, 1) = 0 THEN
    RAISE EXCEPTION 'config_payload_empty' USING ERRCODE = '22023';
  END IF;

  IF v_action = 'CREATE' THEN
    v_sql := format(
      'INSERT INTO public.%I (%s) SELECT %s FROM jsonb_populate_record(NULL::public.%I, $1) AS s RETURNING to_jsonb(public.%I.*)',
      _table_name,
      (SELECT string_agg(format('%I', c), ', ') FROM unnest(v_cols) c),
      (SELECT string_agg(format('s.%I', c), ', ') FROM unnest(v_cols) c),
      _table_name, _table_name);
    EXECUTE v_sql USING v_payload INTO v_new;
  ELSE
    EXECUTE format('SELECT to_jsonb(t.*) FROM public.%I t WHERE t.id = $1', _table_name)
      USING _id INTO v_old;
    IF v_old IS NULL THEN
      RAISE EXCEPTION 'config_record_not_found' USING ERRCODE = 'P0002';
    END IF;

    SELECT string_agg(format('%I = s.%I', c, c), ', ') INTO v_set FROM unnest(v_cols) c;
    v_sql := format(
      'UPDATE public.%I t SET %s FROM jsonb_populate_record(NULL::public.%I, $1) AS s WHERE t.id = $2 RETURNING to_jsonb(t.*)',
      _table_name, v_set, _table_name);
    EXECUTE v_sql USING v_payload, _id INTO v_new;
  END IF;

  v_id := (v_new->>'id')::uuid;

  INSERT INTO public.config_change_log(table_name, record_id, action, old_data, new_data, reason, changed_by, changed_by_role)
  VALUES (_table_name, v_id, v_action, v_old, v_new, _reason, v_uid, public.request_role());

  RETURN v_new;
END;
$function$;
