-- 1. The rules missed by 11: institution and licence child lists use the once-per-request lists.
ALTER POLICY "entity_identifiers_read" ON public."entity_identifiers"
  USING (((entity_id IS NOT NULL) AND (( SELECT licensee_read_all(( SELECT auth.uid() AS uid)) AS licensee_read_all) OR (entity_id = ANY (( SELECT licensee_readable_ids(( SELECT auth.uid() AS uid)) AS licensee_readable_ids)::uuid[])))));
ALTER POLICY "entity_licenses_read" ON public."entity_licenses"
  USING (((entity_id IS NOT NULL) AND (( SELECT licensee_read_all(( SELECT auth.uid() AS uid)) AS licensee_read_all) OR (entity_id = ANY (( SELECT licensee_readable_ids(( SELECT auth.uid() AS uid)) AS licensee_readable_ids)::uuid[])))));
ALTER POLICY "license_conditions_read" ON public."license_conditions"
  USING (((license_id IS NOT NULL) AND (( SELECT license_read_all(( SELECT auth.uid() AS uid)) AS license_read_all) OR (license_id = ANY (( SELECT license_readable_ids(( SELECT auth.uid() AS uid)) AS license_readable_ids)::uuid[])))));
ALTER POLICY "license_certificates_read" ON public."license_certificates"
  USING (((license_id IS NOT NULL) AND (( SELECT license_read_all(( SELECT auth.uid() AS uid)) AS license_read_all) OR (license_id = ANY (( SELECT license_readable_ids(( SELECT auth.uid() AS uid)) AS license_readable_ids)::uuid[])))));
ALTER POLICY "licensee_channels_read" ON public."licensee_channels"
  USING (((licensee_id IS NOT NULL) AND (( SELECT licensee_read_all(( SELECT auth.uid() AS uid)) AS licensee_read_all) OR (licensee_id = ANY (( SELECT licensee_readable_ids(( SELECT auth.uid() AS uid)) AS licensee_readable_ids)::uuid[])))));
ALTER POLICY "licensee_products_read" ON public."licensee_products"
  USING (((licensee_id IS NOT NULL) AND (( SELECT licensee_read_all(( SELECT auth.uid() AS uid)) AS licensee_read_all) OR (licensee_id = ANY (( SELECT licensee_readable_ids(( SELECT auth.uid() AS uid)) AS licensee_readable_ids)::uuid[])))));
ALTER POLICY "entity_external_references_read" ON public."entity_external_references"
  USING (((entity_id IS NOT NULL) AND (( SELECT licensee_read_all(( SELECT auth.uid() AS uid)) AS licensee_read_all) OR (entity_id = ANY (( SELECT licensee_readable_ids(( SELECT auth.uid() AS uid)) AS licensee_readable_ids)::uuid[])))));
ALTER POLICY "license_certificate_signatures_read" ON public."license_certificate_signatures"
  USING (((license_id IS NOT NULL) AND (( SELECT license_read_all(( SELECT auth.uid() AS uid)) AS license_read_all) OR (license_id = ANY (( SELECT license_readable_ids(( SELECT auth.uid() AS uid)) AS license_readable_ids)::uuid[])))));
ALTER POLICY "entity_identity_snapshots_read" ON public."entity_identity_snapshots"
  USING (((entity_id IS NOT NULL) AND (( SELECT licensee_read_all(( SELECT auth.uid() AS uid)) AS licensee_read_all) OR (entity_id = ANY (( SELECT licensee_readable_ids(( SELECT auth.uid() AS uid)) AS licensee_readable_ids)::uuid[])))));

-- 2. The five regulator checks every staff page makes, answered in one request, for the caller only.
CREATE OR REPLACE FUNCTION public.my_regulator_scopes(_checks jsonb) RETURNS jsonb
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT COALESCE(jsonb_agg(public.user_regulator_scope_for(auth.uid(), c.x ->> 'module', c.x ->> 'action') ORDER BY c.n), '[]'::jsonb)
    FROM (SELECT x, n FROM jsonb_array_elements(_checks) WITH ORDINALITY t(x, n) WHERE auth.uid() IS NOT NULL LIMIT 20) c
$$;
REVOKE ALL ON FUNCTION public.my_regulator_scopes(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_regulator_scopes(jsonb) TO authenticated, service_role;

-- 3. The menu: about 300 separate permission checks per page load become one read of the person's permissions.
CREATE OR REPLACE FUNCTION public.sec_get_user_context() RETURNS jsonb
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE
  uid uuid := auth.uid();
  is_bypass boolean;
  ended text[] := '{}';
  result jsonb;
BEGIN
  IF uid IS NULL THEN
    RETURN jsonb_build_object('authenticated', false);
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.sec_user_roles ur
    JOIN public.sec_roles r ON r.id = ur.role_id
    WHERE ur.user_id = uid AND ur.status = 'active' AND r.is_break_glass
  ) INTO is_bypass;

  -- Areas of work whose every responsibility has ended are closed on screen as they are on the server.
  ended := public.my_ended_responsibility_modules();

  SELECT jsonb_build_object(
    'authenticated', true,
    'ended_modules', to_jsonb(ended),
    'user_id', uid,
    'is_bypass', is_bypass,
    'roles', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', r.id, 'key', r.key, 'name', r.name,
        'role_type', r.role_type, 'dashboard_tier', r.dashboard_tier)
        ORDER BY r.name)
      FROM public.sec_user_roles ur
      JOIN public.sec_roles r ON r.id = ur.role_id AND r.status = 'active'
      WHERE ur.user_id = uid AND ur.status = 'active'
    ), '[]'::jsonb),
    'permissions', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('module', up.module_key, 'action', up.action_key))
      FROM public.sec_user_permissions(uid) up WHERE NOT (up.module_key = ANY(ended))
    ), '[]'::jsonb),
    'memberships', public.sec_user_memberships(uid),
    'scopes', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'module', m.key,
        'scope', st.key,
        'values', COALESCE((
          SELECT jsonb_agg(jsonb_build_object('kind', v.value_kind, 'id', v.value_id))
          FROM public.sec_role_scope_values v WHERE v.role_scope_id = rs.id
        ), '[]'::jsonb)))
      FROM public.sec_user_roles ur
      JOIN public.sec_role_scopes rs ON rs.role_id = ur.role_id
      JOIN public.sec_modules m ON m.id = rs.module_id
      JOIN public.sec_scope_types st ON st.id = rs.scope_type_id
      WHERE ur.user_id = uid AND ur.status = 'active'
    ), '[]'::jsonb),
    'routes', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'key', rt.key, 'path', rt.path_pattern, 'match_type', rt.match_type,
        'audience', rt.audience, 'is_protected', rt.is_protected,
        'module', m.key, 'action', p.key, 'priority', rt.priority)
        ORDER BY rt.priority)
      FROM public.sec_routes rt
      LEFT JOIN public.sec_permissions p ON p.id = rt.required_permission_id
      LEFT JOIN public.sec_modules m ON m.id = p.module_id
      WHERE rt.is_active
    ), '[]'::jsonb),
    'navigation', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'key', n.key, 'parent_key', pn.key, 'label', n.label,
        'item_type', n.item_type,
        'href', COALESCE(n.href_override, rt.path_pattern),
        'icon', n.icon_key, 'sort_order', n.sort_order,
        'audience', n.audience, 'admin_only', n.admin_only,
        'module', m.key, 'action', p.key,
        'show_in_sidebar', n.show_in_sidebar,
        'show_in_search', n.show_in_search,
        'keywords', COALESCE(to_jsonb(n.keywords), '[]'::jsonb),
        'allowed', (
          n.required_permission_id IS NULL
          OR is_bypass
          -- the same rules as sec_has_permission, read once for the person instead of once per menu entry
          OR (NOT (m.key = ANY(ended)) AND (m.key, p.key) IN (SELECT up.module_key, up.action_key FROM public.sec_user_permissions(uid) up))
        ))
        ORDER BY n.sort_order)
      FROM public.sec_navigation_items n
      LEFT JOIN public.sec_navigation_items pn ON pn.id = n.parent_id
      LEFT JOIN public.sec_routes rt ON rt.id = n.route_id
      LEFT JOIN public.sec_permissions p ON p.id = n.required_permission_id
      LEFT JOIN public.sec_modules m ON m.id = p.module_id
      WHERE n.is_active AND (n.show_in_sidebar OR n.show_in_search)
    ), '[]'::jsonb)
  ) INTO result;

  RETURN result;
END;
$$;

-- 4. Background jobs call the address recorded for this environment, never a fixed one. Without an
--    address nothing is called: a new installation stays quiet until an administrator sets it.
ALTER TABLE public.app_environment_config ADD COLUMN IF NOT EXISTS functions_url text
  CONSTRAINT app_environment_config_functions_url_chk CHECK (functions_url IS NULL OR functions_url ~ '^https://[^/]+/functions/v1$');
COMMENT ON COLUMN public.app_environment_config.functions_url IS 'Where scheduled jobs reach this environment''s background services. Empty = scheduled jobs call nothing.';
UPDATE public.app_environment_config SET functions_url = 'https://sndfttzqmbkmkcnrvpfn.supabase.co/functions/v1' WHERE environment = 'non_production' AND functions_url IS NULL;

-- The jobs that run every minute or two start a background service only when something is due.
-- Each test repeats the due rule of the service's own claim routine.
CREATE OR REPLACE FUNCTION public.worker_has_work(_function_name text) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
  SELECT CASE _function_name
    WHEN 'notification-event-queue-worker' THEN EXISTS (SELECT 1 FROM public.notification_event_queue
      WHERE (status = 'pending' AND next_attempt_at <= now()) OR (status = 'processing' AND claimed_at < now() - interval '10 minutes'))
    WHEN 'licensing-provisioning-worker' THEN EXISTS (SELECT 1 FROM public.licensing_provisioning_outbox
      WHERE attempts < max_attempts AND ((status IN ('pending','failed') AND next_attempt_at <= now())
         OR (status = 'processing' AND last_attempt_at < now() - interval '10 minutes')))
    WHEN 'integration-retry-worker' THEN EXISTS (SELECT 1 FROM public.integration_retry_queue
      WHERE (status IN ('queued','retry_scheduled') AND next_attempt_at <= now()) OR (status = 'processing' AND leased_until < now()))
    WHEN 'notification-email-retry-worker' THEN EXISTS (SELECT 1 FROM public.notification_dispatch_log
      WHERE channel = 'email' AND status = 'failed' AND poisoned = false AND attempts < 5 AND recipient_email IS NOT NULL
        AND COALESCE(error, '') NOT IN ('no_email', 'recipient_preference_opted_out', 'deferred_to_digest')
        AND COALESCE(error, '') NOT LIKE 'unresolved_required_placeholder%'
        AND COALESCE(error, '') !~* 'no such user|mailbox unavailable|recipient rejected|smtp authentication failed'
        AND (next_attempt_at IS NULL OR next_attempt_at <= now()) AND (claimed_at IS NULL OR claimed_at < now() - interval '10 minutes'))
      OR EXISTS (SELECT 1 FROM public.notification_dispatch_log WHERE channel = 'email' AND status = 'processing'
        AND sent_at IS NULL AND provider_message_id IS NULL AND created_at < now() - interval '30 minutes')
    ELSE true END
$$;
REVOKE ALL ON FUNCTION public.worker_has_work(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.worker_has_work(text) TO service_role;

CREATE OR REPLACE FUNCTION public.notification_worker_kick(_function_name text) RETURNS bigint
    LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public', 'extensions' AS $$
DECLARE
  v_token text; v_req bigint; v_url text;
BEGIN
  IF NOT public.package_job_enabled(_function_name) THEN
    RAISE LOG 'notification_worker_kick(%): skipped, module switched off', _function_name;
    RETURN NULL;
  END IF;
  SELECT functions_url INTO v_url FROM public.app_environment_config LIMIT 1;
  IF v_url IS NULL THEN
    RAISE LOG 'notification_worker_kick(%): skipped, no service address set for this environment', _function_name;
    RETURN NULL;
  END IF;
  IF NOT public.worker_has_work(_function_name) THEN RETURN NULL; END IF;
  v_token := public.issue_worker_token(_function_name);
  SELECT net.http_post(
    url := v_url || '/' || _function_name,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-worker-token', v_token),
    body := jsonb_build_object('triggered_by', 'cron', 'at', now())
  ) INTO v_req;
  RETURN v_req;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'notification_worker_kick(%) failed: %', _function_name, SQLERRM;
  RETURN NULL;
END; $$;

-- 5. The approval notice no longer falls back to the development address.
CREATE OR REPLACE FUNCTION public.trg_registration_approved_notification() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE
  v_portal jsonb;
  v_base text;
  v_login text;
  v_name text;
BEGIN
  IF NEW.status <> 'approved' OR OLD.status IS NOT DISTINCT FROM NEW.status THEN RETURN NEW; END IF;

  SELECT value INTO v_portal FROM public.site_settings WHERE key = 'portal';
  v_base := COALESCE(NULLIF(v_portal->>'base_url', ''), (SELECT NULLIF(value->>'app_base_url', '') FROM public.site_settings WHERE key = 'site_config'), '');
  v_login := COALESCE(v_portal->>'login_url', v_base || '/login');

  v_name := COALESCE(
    NULLIF(btrim(NEW.applicant_name), ''),
    NULLIF(btrim(NEW.applicant_name_alt), ''),
    NULLIF(btrim(COALESCE(NEW.first_name,'') || ' ' || COALESCE(NEW.last_name,'')), ''),
    'Applicant'
  );

  PERFORM public.notification_enqueue_event('registration.approved', 'registration', NEW.id,
    jsonb_build_object(
      'registration_reference', NEW.registration_reference,
      'applicant_name', v_name,
      'applicant_email', NEW.email,
      'sector_id', NEW.sector_id,
      'portal_url', v_base, 'login_url', v_login,
      'cta_url', v_login, 'cta_label', 'Login'),
    'approved');
  RETURN NEW;
END;
$$;
