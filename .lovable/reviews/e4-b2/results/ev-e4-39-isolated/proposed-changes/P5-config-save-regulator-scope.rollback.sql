-- Rollback of P5: restores config_save exactly as it is today and removes the helper.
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
DROP FUNCTION IF EXISTS public.config_regulator_scope_ok(text, jsonb, uuid);
