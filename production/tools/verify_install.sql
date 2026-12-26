-- Read-only assertions. Raises on the first failure; installer transaction cannot commit.
DO $verify$
DECLARE t text; n bigint;
BEGIN
  IF (SELECT count(*) FROM public.regulators WHERE status = 'active') <> 1
     OR NOT EXISTS (SELECT 1 FROM public.regulators WHERE code = 'FSRA' AND status = 'active') THEN
    RAISE EXCEPTION 'Initial activation must contain Saint Lucia FSRA only';
  END IF;
  -- Optional regulators bring their own sectors and are rehearsed separately, always inactive.
  IF COALESCE(current_setting('olras.optional_packages', true), '') = '' AND EXISTS (SELECT 1 FROM public.sectors WHERE name NOT IN (
    'Credit Unions', 'Domestic Insurance & Pension', 'International Insurance', 'International Mutual Funds',
    'Money Services Business', 'Registered Agents & Trustees', 'Saint Lucia Development Bank', 'Virtual Asset Business')) THEN
    RAISE EXCEPTION 'Unconfirmed sector in initial production data';
  END IF;
  IF EXISTS (SELECT 1 FROM cron.job WHERE active) THEN RAISE EXCEPTION 'Scheduled workers are active during initialization'; END IF;
  IF EXISTS (SELECT 1 FROM public.notification_event_configs WHERE is_active) THEN RAISE EXCEPTION 'Notification delivery is active'; END IF;
  IF EXISTS (SELECT 1 FROM public.app_environment_config WHERE functions_url IS NOT NULL) THEN RAISE EXCEPTION 'Worker endpoint configured before commissioning'; END IF;
  FOREACH t IN ARRAY ARRAY['applications', 'licensees', 'licenses', 'complaints', 'examinations', 'return_filings',
    'notification_event_queue', 'notification_outbox', 'payment_gateway_configs', 'payment_gateway_credentials',
    'email_provider_secrets', 'integration_connections', 'profiles', 'pre_license_users', 'qa_identity_registry'] LOOP
    IF to_regclass('public.' || t) IS NOT NULL THEN
      EXECUTE format('SELECT count(*) FROM public.%I', t) INTO n;
      IF n <> 0 THEN RAISE EXCEPTION 'Unexpected business, credential or test rows: % (%)', t, n; END IF;
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM public.app_environment_config WHERE app_sign_in_enforced_from <> '-infinity') THEN
    RAISE EXCEPTION 'Sessions from outside the app''s own sign-in would be accepted';
  END IF;
  IF EXISTS (SELECT 1 FROM public.sec_user_roles) THEN RAISE EXCEPTION 'Development role grants were transferred'; END IF;
  IF to_regprocedure('public.return_workflow_view(uuid)') IS NULL
     OR to_regprocedure('public.password_change_session_allowed()') IS NULL THEN
    RAISE EXCEPTION 'Latest scoped workflow/password correction is missing';
  END IF;
  IF pg_get_functiondef('public.second_factor_satisfied()'::regprocedure) NOT LIKE '%force_password_change%' THEN
    RAISE EXCEPTION 'Production password-change boundary is not enforced';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='review_comments'
      AND policyname='review_comments_select' AND qual LIKE '%can_read_review_comments%') THEN
    RAISE EXCEPTION 'Latest internal review privacy correction is missing';
  END IF;
  IF EXISTS (SELECT 1 FROM auth.users) THEN RAISE EXCEPTION 'Development authentication accounts were transferred'; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
                 WHERE NOT t.tgisinternal AND n.nspname = 'auth' AND c.relname = 'users' AND t.tgname = 'on_auth_user_created') THEN
    RAISE EXCEPTION 'New sign-ups would not receive their application record';
  END IF;
  IF EXISTS (SELECT 1 FROM (VALUES ('documents'), ('secure-documents'), ('avatars'), ('branding-assets'),
      ('correspondence'), ('entity-access-requests'), ('entity-change-evidence'), ('fp-evidence'),
      ('license-certificates'), ('payment-documents'), ('return-uploads'), ('support-attachments'),
      ('audit-exports'), ('certificate-assets')) AS need(name)
      WHERE NOT EXISTS (SELECT 1 FROM storage.buckets b WHERE b.id = need.name)) THEN
    RAISE EXCEPTION 'A file storage bucket is missing';
  END IF;
  IF (SELECT count(*) FROM pg_policies WHERE schemaname = 'storage') < 40 THEN
    RAISE EXCEPTION 'File storage access rules are missing';
  END IF;
  IF public.cert_v2_guard_ok() THEN RAISE EXCEPTION 'Certification tooling enabled'; END IF;
  IF EXISTS (SELECT 1 FROM pg_constraint WHERE connamespace = 'public'::regnamespace AND NOT convalidated) THEN
    RAISE EXCEPTION 'Unvalidated constraints remain';
  END IF;
END $verify$;
SELECT 'SQL installation assertions passed; hosted services NOT certified' AS result;