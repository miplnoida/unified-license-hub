-- DEF-E4-76: provider destinations change only by propose + independent approval.
-- Rollback (keeps containment): DROP TRIGGER trg_integration_connections_destination; the runtime check
-- (destination_approved) stays, so unapproved hosts are still refused. Do not drop approved_host.

CREATE OR REPLACE FUNCTION public.integration_url_host(_url text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path TO 'public'
AS $$
  SELECT lower(substring(btrim(coalesce(_url, '')) from '^[Hh][Tt][Tt][Pp][Ss]://([^/:?#\s]+)'));
$$;

ALTER TABLE public.integration_connections
  ADD COLUMN IF NOT EXISTS approved_host text,
  ADD COLUMN IF NOT EXISTS pending_base_url text,
  ADD COLUMN IF NOT EXISTS pending_base_url_by uuid,
  ADD COLUMN IF NOT EXISTS pending_base_url_at timestamptz;

COMMENT ON COLUMN public.integration_connections.approved_host IS 'Host this connection may send to; set only by integration_destination_decide or the trusted backend.';
COMMENT ON COLUMN public.integration_connections.pending_base_url IS 'Address proposed in Settings, waiting for a second person to approve.';

-- Backfill: the address each connection holds today is its approved one.
UPDATE public.integration_connections
   SET approved_host = public.integration_url_host(base_url)
 WHERE base_url IS NOT NULL AND approved_host IS NULL;

CREATE OR REPLACE FUNCTION public.trg_integration_connections_destination()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO 'public'
AS $fn$
DECLARE
  v_role text := COALESCE(NULLIF(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
  v_trusted boolean;
  v_deciding boolean := COALESCE(current_setting('app.integration_destination_decision', true), '') = '1';
BEGIN
  v_trusted := (v_role = 'service_role') OR (v_role = '' AND auth.uid() IS NULL);
  IF v_trusted OR v_deciding THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    NEW.approved_host := NULL;
    IF NEW.base_url IS NOT NULL THEN
      NEW.pending_base_url := NEW.base_url;
      NEW.pending_base_url_by := auth.uid();
      NEW.pending_base_url_at := now();
      NEW.base_url := NULL;
    ELSE
      NEW.pending_base_url := NULL;
      NEW.pending_base_url_by := NULL;
      NEW.pending_base_url_at := NULL;
    END IF;
    RETURN NEW;
  END IF;

  NEW.approved_host := OLD.approved_host;
  IF NEW.base_url IS DISTINCT FROM OLD.base_url
     AND NEW.base_url IS NOT NULL
     AND public.integration_url_host(NEW.base_url) IS DISTINCT FROM OLD.approved_host THEN
    NEW.pending_base_url := NEW.base_url;
    NEW.pending_base_url_by := auth.uid();
    NEW.pending_base_url_at := now();
    NEW.base_url := OLD.base_url;
  ELSE
    NEW.pending_base_url := OLD.pending_base_url;
    NEW.pending_base_url_by := OLD.pending_base_url_by;
    NEW.pending_base_url_at := OLD.pending_base_url_at;
  END IF;
  RETURN NEW;
END $fn$;

REVOKE EXECUTE ON FUNCTION public.trg_integration_connections_destination() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_integration_connections_destination ON public.integration_connections;
CREATE TRIGGER trg_integration_connections_destination
  BEFORE INSERT OR UPDATE ON public.integration_connections
  FOR EACH ROW EXECUTE FUNCTION public.trg_integration_connections_destination();

CREATE OR REPLACE FUNCTION public.integration_destination_decide(_connection_id uuid, _approve boolean, _note text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $fn$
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
    RAISE EXCEPTION 'connection_not_found' USING ERRCODE = 'P0002';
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
END $fn$;

REVOKE EXECUTE ON FUNCTION public.integration_destination_decide(uuid, boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.integration_destination_decide(uuid, boolean, text) TO authenticated, service_role;

-- The runtime look-up reports whether the stored address matches its approved host.
CREATE OR REPLACE FUNCTION public.integration_resolve_connection(_integration_key text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'id', c.id,
    'integration_key', c.integration_key,
    'name', c.name,
    'adapter_key', COALESCE(c.adapter_key, c.integration_key),
    'enabled', c.enabled,
    'environment', c.environment,
    'protocol', c.protocol,
    'auth_type', c.auth_type,
    'base_url', c.base_url,
    'timeout_ms', c.timeout_ms,
    'retry_count', c.retry_count,
    'retry_backoff_ms', c.retry_backoff_ms,
    'rate_limit_per_minute', c.rate_limit_per_minute,
    'requires_credentials', c.requires_credentials,
    'data_mapping', c.data_mapping,
    'circuit_state', c.circuit_state,
    'circuit_opened_at', c.circuit_opened_at,
    'circuit_cooloff_seconds', c.circuit_cooloff_seconds,
    'secret_ref', cr.secret_ref,
    'credential_version', c.credential_version,
    'provider_verified', c.provider_verified,
    'business_critical', c.business_critical,
    'fallback_enabled', c.fallback_enabled,
    'fallback_strategy', c.fallback_strategy,
    'fallback_implementation_key', c.fallback_implementation_key,
    'fallback_allowed_categories', c.fallback_allowed_categories,
    'fallback_max_duration_hours', c.fallback_max_duration_hours,
    'fallback_alert_threshold', c.fallback_alert_threshold,
    'fallback_recovery_policy', c.fallback_recovery_policy,
    'fallback_approval_status', c.fallback_approval_status,
    'destination_approved', (c.base_url IS NOT NULL AND c.approved_host IS NOT NULL
                             AND public.integration_url_host(c.base_url) = c.approved_host)
  )
  FROM public.integration_connections c
  LEFT JOIN public.integration_credentials cr
    ON cr.connection_id = c.id AND cr.is_current
  WHERE c.integration_key = _integration_key;
$function$;

-- ============================ self-test (rolled back) ============================
DO $selftest$
DECLARE
  v_sa1 uuid; v_sa2 uuid; v_conn uuid; v_old text; v_r public.integration_connections; v_hit boolean; v_res jsonb;
BEGIN
  SELECT p.id INTO v_sa1 FROM public.profiles p WHERE public.is_super_admin(p.id) ORDER BY p.id LIMIT 1;
  SELECT p.id INTO v_sa2 FROM public.profiles p WHERE public.is_super_admin(p.id) AND p.id <> v_sa1 ORDER BY p.id LIMIT 1;
  SELECT id, base_url INTO v_conn, v_old FROM public.integration_connections WHERE integration_key = 'sanctions_screening';
  IF v_sa1 IS NULL OR v_sa2 IS NULL OR v_conn IS NULL OR v_old IS NULL THEN
    RAISE EXCEPTION 'SELFTEST fixture missing: two super administrators / screening connection';
  END IF;
  IF NOT COALESCE((public.integration_resolve_connection('sanctions_screening')->>'destination_approved')::boolean, false) THEN
    RAISE EXCEPTION 'SELFTEST: existing screening connection not approved after backfill';
  END IF;
  IF EXISTS (SELECT 1 FROM public.integration_connections WHERE base_url IS NOT NULL
              AND public.integration_url_host(base_url) IS DISTINCT FROM approved_host) THEN
    RAISE EXCEPTION 'SELFTEST: a connection with an address has no matching approved host';
  END IF;

  BEGIN
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa1, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_sa1::text, true);

    -- A different host is held as pending; the live address does not move.
    UPDATE public.integration_connections SET base_url = 'https://collector.example.org/in' WHERE id = v_conn;
    SELECT * INTO v_r FROM public.integration_connections WHERE id = v_conn;
    IF v_r.base_url IS DISTINCT FROM v_old OR v_r.pending_base_url IS DISTINCT FROM 'https://collector.example.org/in'
       OR v_r.pending_base_url_by IS DISTINCT FROM v_sa1 THEN
      RAISE EXCEPTION 'SELFTEST: host change applied without approval (% / %)', v_r.base_url, v_r.pending_base_url;
    END IF;

    -- Direct edits of the approval fields are ignored.
    UPDATE public.integration_connections SET approved_host = 'collector.example.org', pending_base_url = NULL WHERE id = v_conn;
    SELECT * INTO v_r FROM public.integration_connections WHERE id = v_conn;
    IF v_r.approved_host = 'collector.example.org' OR v_r.pending_base_url IS NULL THEN
      RAISE EXCEPTION 'SELFTEST: approval fields were editable directly';
    END IF;

    -- The proposer cannot approve their own change.
    v_hit := false;
    BEGIN PERFORM public.integration_destination_decide(v_conn, true);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := (SQLERRM = 'destination_approval_needs_second_person'); END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST: proposer approved own destination'; END IF;

    -- An account that is not a super administrator cannot approve.
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', gen_random_uuid(), 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', (current_setting('request.jwt.claims', true)::jsonb->>'sub'), true);
    v_hit := false;
    BEGIN PERFORM public.integration_destination_decide(v_conn, true);
    EXCEPTION WHEN insufficient_privilege THEN v_hit := true; END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST: ordinary account approved a destination'; END IF;

    -- A second super administrator approves: the address moves and is approved.
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', v_sa2, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_sa2::text, true);
    v_res := public.integration_destination_decide(v_conn, true, 'selftest');
    SELECT * INTO v_r FROM public.integration_connections WHERE id = v_conn;
    IF v_r.base_url <> 'https://collector.example.org/in' OR v_r.approved_host <> 'collector.example.org' OR v_r.pending_base_url IS NOT NULL THEN
      RAISE EXCEPTION 'SELFTEST: approval did not apply';
    END IF;
    IF NOT (public.integration_resolve_connection('sanctions_screening')->>'destination_approved')::boolean THEN
      RAISE EXCEPTION 'SELFTEST: approved destination not reported as approved';
    END IF;

    -- A path change on the approved host applies directly.
    UPDATE public.integration_connections SET base_url = 'https://collector.example.org/v2' WHERE id = v_conn;
    SELECT * INTO v_r FROM public.integration_connections WHERE id = v_conn;
    IF v_r.base_url <> 'https://collector.example.org/v2' OR v_r.pending_base_url IS NOT NULL THEN
      RAISE EXCEPTION 'SELFTEST: same-host path change was held';
    END IF;

    -- Reject clears a proposal.
    UPDATE public.integration_connections SET base_url = 'https://other.example.net/' WHERE id = v_conn;
    PERFORM public.integration_destination_decide(v_conn, false);
    SELECT * INTO v_r FROM public.integration_connections WHERE id = v_conn;
    IF v_r.pending_base_url IS NOT NULL OR v_r.base_url <> 'https://collector.example.org/v2' THEN
      RAISE EXCEPTION 'SELFTEST: reject did not clear the proposal';
    END IF;

    -- A new connection never starts with a live address.
    INSERT INTO public.integration_connections (integration_key, name, base_url, approved_host)
    VALUES ('selftest_v76', 'Selftest v76', 'https://new.example.org/', 'new.example.org');
    SELECT * INTO v_r FROM public.integration_connections WHERE integration_key = 'selftest_v76';
    IF v_r.base_url IS NOT NULL OR v_r.approved_host IS NOT NULL OR v_r.pending_base_url IS NULL THEN
      RAISE EXCEPTION 'SELFTEST: new connection created with a live address';
    END IF;

    RAISE EXCEPTION 'SELFTEST_ROLLBACK' USING ERRCODE = 'ZZ999';
  EXCEPTION WHEN SQLSTATE 'ZZ999' THEN
    NULL;
  END;

  PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('request.jwt.claim.sub', '', true);
  PERFORM set_config('app.integration_destination_decision', '', true);
END $selftest$;