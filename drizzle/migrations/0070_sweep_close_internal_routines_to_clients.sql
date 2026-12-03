-- Routine sweep (DEF-E4-64): owner-rights routines that write, carry no caller check, are not called by any
-- screen, by any caller-rights routine, by any access rule, column default or view. Same closure as items 1 / 0057.
DO $sweep$
DECLARE
  v_names text[] := ARRAY[
    'issue_worker_token','consume_worker_token','create_notification','log_compliance_audit_as_actor',
    'log_security_event_as_actor','log_workflow_authz_denial','wb_grant_template','notification_digest_build',
    'notification_digest_dispatch','notification_digest_mark','notification_record_delivery','notification_enqueue_event',
    'integration_record_outcome','integration_record_fallback','integration_retry_claim','integration_retry_enqueue',
    'integration_retry_heartbeat','integration_retry_record_outcome','integration_alert_sweep','escalation_sweep',
    'escalation_notify','correspondence_sla_sweep','license_expiry_sweep','mark_expired_licenses',
    'purge_expired_audit_exports','reap_stuck_notification_event_queue','expire_delegation_rules',
    'notify_application_rfi_deadlines','notify_upcoming_form_versions','provision_application_entity',
    'registration_licensing_handoff','repair_application_workflow','resume_registration_workflow','entity_link_license',
    'bootstrap_supervisory_profile','ai_governance_record_attempt','conduct_ai_insight_record'];
  v_name text;
  f record;
  v_dep text;
  v_closed int := 0;
BEGIN
  FOREACH v_name IN ARRAY v_names LOOP
    -- Dependency guard: anything that would run this routine with the caller's own rights blocks the change.
    SELECT string_agg(x.d, ', ') INTO v_dep FROM (
      SELECT 'routine ' || q.proname AS d FROM pg_proc q JOIN pg_namespace ns ON ns.oid = q.pronamespace
       WHERE ns.nspname = 'public' AND NOT q.prosecdef AND q.proname <> v_name AND q.prosrc ~ ('\m' || v_name || '\s*\(')
      UNION ALL
      SELECT 'rule ' || pl.tablename || '/' || pl.policyname FROM pg_policies pl
       WHERE COALESCE(pl.qual, '') || ' ' || COALESCE(pl.with_check, '') ~ ('\m' || v_name || '\s*\(')
      UNION ALL
      SELECT 'default ' || c.relname FROM pg_attrdef ad JOIN pg_class c ON c.oid = ad.adrelid
       WHERE pg_get_expr(ad.adbin, ad.adrelid) ~ ('\m' || v_name || '\s*\(')
      UNION ALL
      SELECT 'view ' || v.viewname FROM pg_views v
       WHERE v.schemaname = 'public' AND v.definition ~ ('\m' || v_name || '\s*\(')
    ) x;
    IF v_dep IS NOT NULL THEN
      RAISE EXCEPTION 'sweep: % is still used with caller rights by: %', v_name, v_dep;
    END IF;

    FOR f IN SELECT p.oid::regprocedure AS sig, p.prosecdef FROM pg_proc p JOIN pg_namespace ns ON ns.oid = p.pronamespace
              WHERE ns.nspname = 'public' AND p.proname = v_name LOOP
      IF NOT f.prosecdef THEN
        RAISE EXCEPTION 'sweep: % is not an owner-rights routine', f.sig;
      END IF;
      EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated', f.sig);
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role', f.sig);
      v_closed := v_closed + 1;
    END LOOP;
  END LOOP;

  -- Read-back: no client role can run any of them; the trusted backend can.
  IF EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace ns ON ns.oid = p.pronamespace
              WHERE ns.nspname = 'public' AND p.proname = ANY (v_names)
                AND (has_function_privilege('authenticated', p.oid, 'EXECUTE')
                  OR has_function_privilege('anon', p.oid, 'EXECUTE')
                  OR NOT has_function_privilege('service_role', p.oid, 'EXECUTE'))) THEN
    RAISE EXCEPTION 'sweep: read-back failed';
  END IF;
  IF v_closed < array_length(v_names, 1) THEN
    RAISE EXCEPTION 'sweep: expected at least % routines, closed %', array_length(v_names, 1), v_closed;
  END IF;
END
$sweep$;