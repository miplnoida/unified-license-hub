-- Module 19: the Super Administrator shortcut no longer bypasses a switched-off module.
CREATE OR REPLACE FUNCTION public.enforce_permission(_module text, _action text)
 RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'authentication required for %.%', _module, _action
      USING ERRCODE = '42501';
  END IF;
  IF NOT public.package_module_enabled(_module) THEN
    RAISE EXCEPTION 'module_switched_off: % is not part of the active package', _module
      USING ERRCODE = '42501';
  END IF;
  IF public.is_super_admin(v_uid) THEN
    RETURN;
  END IF;
  IF NOT public.has_permission(v_uid, _module, _action) THEN
    RAISE EXCEPTION 'permission denied: %.%', _module, _action
      USING ERRCODE = '42501';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_act_on_fp(_user uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT public.package_module_enabled('fit_and_proper') AND (public.is_super_admin(_user)
      OR public.has_permission(_user,'fit_and_proper','workflow_action')
      OR public.has_permission(_user,'fit_and_proper','edit')
      OR public.has_permission(_user,'fit_and_proper','create'));
$function$;

CREATE OR REPLACE FUNCTION public.can_manage_fp_config(_user uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT public.package_module_enabled('fit_and_proper') AND (public.is_super_admin(_user)
      OR public.has_permission(_user,'fit_and_proper','manage_config'));
$function$;

-- Staff can ask whether a module is on (used by the screens' refusal wording and by checks).
CREATE OR REPLACE FUNCTION public.package_module_status(_module text)
 RETURNS boolean LANGUAGE sql STABLE SECURITY INVOKER SET search_path TO 'public'
AS $function$ SELECT public.package_module_enabled(_module); $function$;
REVOKE ALL ON FUNCTION public.package_module_status(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.package_module_status(text) TO authenticated, service_role;

-- DEF-E3-268: an unknown integration connection answers "not found" (404), not a server error.
CREATE OR REPLACE FUNCTION public.integration_connection_dependencies(_connection_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_key text;
  v_recent bigint;
  v_pending bigint;
BEGIN
  PERFORM public.enforce_permission('settings','view');
  SELECT integration_key INTO v_key FROM public.integration_connections WHERE id = _connection_id;
  IF v_key IS NULL THEN
    RAISE EXCEPTION 'connection_not_found' USING ERRCODE = 'PT404';
  END IF;

  SELECT COUNT(DISTINCT COALESCE(entity_id::text, id::text))
    INTO v_recent
  FROM public.integration_logs
  WHERE integration_key = v_key AND created_at > now() - interval '30 days';

  SELECT COUNT(*) INTO v_pending
  FROM public.integration_logs
  WHERE integration_key = v_key AND status = 'pending';

  RETURN jsonb_build_object(
    'integration_key', v_key,
    'recent_dependent_records', v_recent,
    'in_flight_events', v_pending
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION public.integration_connection_save(_payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_id uuid := NULLIF(_payload->>'id','')::uuid;
  v_before jsonb;
  v_url text := NULLIF(trim(_payload->>'base_url'), '');
  v_requires boolean := COALESCE((_payload->>'requires_credentials')::boolean, true);
  v_key text := lower(trim(COALESCE(_payload->>'integration_key','')));
  v_env text := COALESCE(NULLIF(_payload->>'environment',''), 'sandbox');
BEGIN
  PERFORM public.enforce_permission('settings','edit');

  IF v_key = '' THEN
    RAISE EXCEPTION 'integration_key_required' USING ERRCODE = '22023';
  END IF;
  IF COALESCE(trim(_payload->>'name'),'') = '' THEN
    RAISE EXCEPTION 'name_required' USING ERRCODE = '22023';
  END IF;
  IF v_env NOT IN ('sandbox','production') THEN
    RAISE EXCEPTION 'invalid_environment' USING ERRCODE = '22023';
  END IF;

  IF COALESCE(_payload->>'protocol','REST') IN ('REST','SOAP','WEBHOOK','GRAPHQL') THEN
    IF v_url IS NULL OR v_url !~* '^https://[^\s]+$' THEN
      RAISE EXCEPTION 'base_url_must_be_https' USING ERRCODE = '22023';
    END IF;
  END IF;

  IF v_id IS NOT NULL THEN
    SELECT to_jsonb(c) INTO v_before FROM public.integration_connections c WHERE c.id = v_id;
    IF v_before IS NULL THEN
      RAISE EXCEPTION 'connection_not_found' USING ERRCODE = 'PT404';
    END IF;
  END IF;

  IF v_id IS NULL THEN
    INSERT INTO public.integration_connections (
      integration_key, name, description, category, type, protocol, base_url,
      auth_type, requires_credentials, timeout_ms, retry_count, retry_backoff_ms,
      data_mapping, enabled, environment, owner_team, owner_user_id, adapter_key,
      circuit_failure_threshold, circuit_cooloff_seconds, rate_limit_per_minute,
      created_by, updated_by
    ) VALUES (
      v_key,
      trim(_payload->>'name'),
      NULLIF(_payload->>'description',''),
      NULLIF(_payload->>'category',''),
      COALESCE(_payload->>'type','outbound'),
      COALESCE(_payload->>'protocol','REST'),
      v_url,
      COALESCE(_payload->>'auth_type','api_key'),
      v_requires,
      COALESCE((_payload->>'timeout_ms')::integer, 15000),
      COALESCE((_payload->>'retry_count')::integer, 3),
      COALESCE((_payload->>'retry_backoff_ms')::integer, 2000),
      COALESCE(_payload->'data_mapping', '{}'::jsonb),
      COALESCE((_payload->>'enabled')::boolean, true),
      v_env,
      NULLIF(_payload->>'owner_team',''),
      NULLIF(_payload->>'owner_user_id','')::uuid,
      COALESCE(NULLIF(_payload->>'adapter_key',''), v_key),
      COALESCE((_payload->>'circuit_failure_threshold')::integer, 5),
      COALESCE((_payload->>'circuit_cooloff_seconds')::integer, 300),
      NULLIF(_payload->>'rate_limit_per_minute','')::integer,
      auth.uid(), auth.uid()
    )
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.integration_connections SET
      name = trim(_payload->>'name'),
      description = NULLIF(_payload->>'description',''),
      category = NULLIF(_payload->>'category',''),
      type = COALESCE(_payload->>'type', type),
      protocol = COALESCE(_payload->>'protocol', protocol),
      base_url = v_url,
      auth_type = COALESCE(_payload->>'auth_type', auth_type),
      requires_credentials = v_requires,
      timeout_ms = COALESCE((_payload->>'timeout_ms')::integer, timeout_ms),
      retry_count = COALESCE((_payload->>'retry_count')::integer, retry_count),
      retry_backoff_ms = COALESCE((_payload->>'retry_backoff_ms')::integer, retry_backoff_ms),
      data_mapping = COALESCE(_payload->'data_mapping', data_mapping),
      environment = v_env,
      owner_team = COALESCE(NULLIF(_payload->>'owner_team',''), owner_team),
      owner_user_id = COALESCE(NULLIF(_payload->>'owner_user_id','')::uuid, owner_user_id),
      adapter_key = COALESCE(NULLIF(_payload->>'adapter_key',''), adapter_key, v_key),
      circuit_failure_threshold = COALESCE((_payload->>'circuit_failure_threshold')::integer, circuit_failure_threshold),
      circuit_cooloff_seconds = COALESCE((_payload->>'circuit_cooloff_seconds')::integer, circuit_cooloff_seconds),
      rate_limit_per_minute = COALESCE(NULLIF(_payload->>'rate_limit_per_minute','')::integer, rate_limit_per_minute),
      updated_by = auth.uid()
    WHERE id = v_id;
  END IF;

  PERFORM public.log_compliance_audit(
    CASE WHEN v_before IS NULL THEN 'CREATE' ELSE 'UPDATE' END::compliance_audit_action,
    'integration_connection', v_id::text, v_before,
    (SELECT to_jsonb(c) FROM public.integration_connections c WHERE c.id = v_id),
    NULL, NULL, NULL,
    jsonb_build_object('event','ADMIN_INTEGRATION_UPDATED','integration_key', v_key)
  );

  RETURN v_id;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.integration_connection_set_enabled(_connection_id uuid, _enabled boolean, _justification text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_before jsonb;
BEGIN
  PERFORM public.enforce_permission('settings','edit');

  SELECT to_jsonb(c) INTO v_before FROM public.integration_connections c WHERE c.id = _connection_id;
  IF v_before IS NULL THEN
    RAISE EXCEPTION 'connection_not_found' USING ERRCODE = 'PT404';
  END IF;

  IF NOT _enabled AND COALESCE(length(trim(_justification)), 0) < 10 THEN
    RAISE EXCEPTION 'justification_required' USING ERRCODE = '22023';
  END IF;

  UPDATE public.integration_connections SET
    enabled = _enabled,
    status = CASE WHEN _enabled THEN status ELSE 'inactive' END,
    disabled_reason = CASE WHEN _enabled THEN NULL ELSE trim(_justification) END,
    disabled_at = CASE WHEN _enabled THEN NULL ELSE now() END,
    disabled_by = CASE WHEN _enabled THEN NULL ELSE auth.uid() END,
    updated_by = auth.uid()
  WHERE id = _connection_id;

  PERFORM public.log_compliance_audit(
    'UPDATE'::compliance_audit_action,
    'integration_connection', _connection_id::text, v_before,
    (SELECT to_jsonb(c) FROM public.integration_connections c WHERE c.id = _connection_id),
    CASE WHEN _enabled THEN NULL ELSE trim(_justification) END, NULL, NULL,
    jsonb_build_object('event', CASE WHEN _enabled THEN 'INTEGRATION_ENABLED' ELSE 'INTEGRATION_DISABLED' END)
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION public.integration_credentials_rotate(_connection_id uuid, _secret_ref text, _key_prefix text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_version integer;
  v_hint text;
BEGIN
  PERFORM public.enforce_permission('settings','edit');

  IF NOT EXISTS (SELECT 1 FROM public.integration_connections WHERE id = _connection_id) THEN
    RAISE EXCEPTION 'connection_not_found' USING ERRCODE = 'PT404';
  END IF;
  IF COALESCE(trim(_secret_ref),'') = '' THEN
    RAISE EXCEPTION 'secret_ref_required' USING ERRCODE = '22023';
  END IF;

  SELECT COALESCE(MAX(version), 0) + 1 INTO v_version
  FROM public.integration_credentials WHERE connection_id = _connection_id;

  UPDATE public.integration_credentials
     SET is_current = false, superseded_at = now()
   WHERE connection_id = _connection_id AND is_current;

  v_hint := '••••••••' || COALESCE(right(NULLIF(trim(_key_prefix),''), 4), '');

  INSERT INTO public.integration_credentials (
    connection_id, secret_ref, key_prefix, masked_hint, version, is_current, rotated_by
  ) VALUES (
    _connection_id, trim(_secret_ref), NULLIF(trim(_key_prefix),''), v_hint, v_version, true, auth.uid()
  );

  PERFORM public.log_compliance_audit(
    'UPDATE'::compliance_audit_action,
    'integration_credentials', _connection_id::text, NULL,
    jsonb_build_object('version', v_version, 'secret_ref', trim(_secret_ref)),
    NULL, NULL, NULL,
    jsonb_build_object('event','INTEGRATION_CREDENTIALS_ROTATED')
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION public.integration_destination_decide(_connection_id uuid, _approve boolean, _note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_row public.integration_connections;
  v_before jsonb;
  v_host text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_row FROM public.integration_connections WHERE id = _connection_id FOR UPDATE;
  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'connection_not_found' USING ERRCODE = 'PT404';
  END IF;
  IF v_row.pending_base_url IS NULL THEN
    RAISE EXCEPTION 'no_pending_destination' USING ERRCODE = '22023';
  END IF;

  IF _approve THEN
    IF NOT public.is_super_admin(v_uid) THEN
      RAISE EXCEPTION 'destination_approval_super_admin_only' USING ERRCODE = '42501';
    END IF;
    IF v_row.pending_base_url_by IS NOT DISTINCT FROM v_uid THEN
      RAISE EXCEPTION 'destination_approval_needs_second_person' USING ERRCODE = '42501';
    END IF;
    v_host := public.integration_url_host(v_row.pending_base_url);
    IF v_host IS NULL OR v_row.pending_base_url ~ '@' THEN
      RAISE EXCEPTION 'destination_not_allowed' USING ERRCODE = '22023';
    END IF;
  ELSE
    IF NOT (public.is_super_admin(v_uid)
            OR (v_row.pending_base_url_by = v_uid AND public.has_permission(v_uid, 'settings', 'edit'))) THEN
      RAISE EXCEPTION 'permission_denied' USING ERRCODE = '42501';
    END IF;
  END IF;

  v_before := jsonb_build_object('base_url', v_row.base_url, 'approved_host', v_row.approved_host,
                                 'pending_base_url', v_row.pending_base_url, 'proposed_by', v_row.pending_base_url_by);

  PERFORM set_config('app.integration_destination_decision', '1', true);
  IF _approve THEN
    UPDATE public.integration_connections
       SET base_url = v_row.pending_base_url, approved_host = v_host,
           pending_base_url = NULL, pending_base_url_by = NULL, pending_base_url_at = NULL,
           updated_by = v_uid
     WHERE id = _connection_id;
  ELSE
    UPDATE public.integration_connections
       SET pending_base_url = NULL, pending_base_url_by = NULL, pending_base_url_at = NULL,
           updated_by = v_uid
     WHERE id = _connection_id;
  END IF;
  PERFORM set_config('app.integration_destination_decision', '', true);

  PERFORM public.log_compliance_audit(
    (CASE WHEN _approve THEN 'APPROVE' ELSE 'REJECT' END)::compliance_audit_action,
    'integration_connection', _connection_id::text, v_before,
    (SELECT jsonb_build_object('base_url', c.base_url, 'approved_host', c.approved_host)
       FROM public.integration_connections c WHERE c.id = _connection_id),
    NULLIF(btrim(coalesce(_note, '')), ''), NULL, NULL,
    jsonb_build_object('event', 'ADMIN_INTEGRATION_DESTINATION_DECIDED', 'integration_key', v_row.integration_key,
                       'approved', _approve, 'proposed_by', v_row.pending_base_url_by)
  );

  RETURN jsonb_build_object('connection_id', _connection_id, 'approved', _approve);
END $function$
;
