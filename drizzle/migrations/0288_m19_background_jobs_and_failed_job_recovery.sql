-- 1. Background jobs can only be started by the schedule or the trusted backend.
REVOKE EXECUTE ON FUNCTION public.worker_kick(text) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.notification_worker_kick(text) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.escalation_health_sweep(integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.worker_kick(text) TO service_role;
GRANT EXECUTE ON FUNCTION public.notification_worker_kick(text) TO service_role;
GRANT EXECUTE ON FUNCTION public.escalation_health_sweep(integer) TO service_role;

-- 2. Operators of the retry console: settings edit or integration manage.
CREATE OR REPLACE FUNCTION public.integration_retry_assert_operator()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT (public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(), 'settings', 'edit')
          OR public.has_permission(auth.uid(), 'integration_management', 'manage')) THEN
    RAISE EXCEPTION 'not_authorized_integration_retry' USING ERRCODE = '42501';
  END IF;
END; $function$;

-- 3. Operator-started worker run (logged); only the two recovery workers.
CREATE OR REPLACE FUNCTION public.integration_operator_run_worker(_worker text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_req bigint;
BEGIN
  PERFORM public.integration_retry_assert_operator();
  IF _worker IS NULL OR _worker NOT IN ('integration-retry-worker','licensing-provisioning-worker') THEN
    RAISE EXCEPTION 'unknown_worker' USING ERRCODE = '22023';
  END IF;
  v_req := public.notification_worker_kick(_worker);
  IF v_req IS NULL THEN
    RAISE EXCEPTION 'worker_start_failed' USING ERRCODE = 'P0001';
  END IF;
  PERFORM public.log_compliance_audit(
    'OVERRIDE'::public.compliance_audit_action, 'background_worker', _worker,
    NULL, jsonb_build_object('request_id', v_req), 'Worker started on demand by an operator', NULL, NULL,
    jsonb_build_object('event','integration.worker.manual_run'));
  RETURN jsonb_build_object('worker', _worker, 'request_id', v_req, 'requested_at', now());
END; $function$;
REVOKE EXECUTE ON FUNCTION public.integration_operator_run_worker(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.integration_operator_run_worker(text) TO authenticated, service_role;

-- 4. Integration logs: readable with the integration or settings view right.
DROP POLICY IF EXISTS "integration_logs admin read" ON public.integration_logs;
CREATE POLICY "integration_logs admin read" ON public.integration_logs
  FOR SELECT TO authenticated
  USING (
    (select public.has_role((select auth.uid()), 'super_admin'::public.app_role))
    OR (select public.has_role((select auth.uid()), 'admin'::public.app_role))
    OR (select public.has_permission((select auth.uid()), 'integration_management', 'view'))
    OR (select public.has_permission((select auth.uid()), 'settings', 'view'))
  );

-- 5. Licence set-up jobs: replay record, list and replay command.
ALTER TABLE public.licensing_provisioning_outbox
  ADD COLUMN IF NOT EXISTS replay_count integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS replayed_at timestamptz,
  ADD COLUMN IF NOT EXISTS replayed_by uuid,
  ADD COLUMN IF NOT EXISTS replay_note text;

CREATE OR REPLACE FUNCTION public.licensing_provisioning_task_list(_status text DEFAULT NULL)
 RETURNS TABLE (id uuid, application_id uuid, application_number text, task_key text, status text,
                attempts integer, max_attempts integer, last_error text, last_attempt_at timestamptz,
                next_attempt_at timestamptz, succeeded_at timestamptz, created_at timestamptz,
                replay_count integer, replayed_at timestamptz, replay_note text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT (public.is_super_admin(auth.uid())
       OR public.has_permission(auth.uid(), 'integration_management', 'view')
       OR public.has_permission(auth.uid(), 'settings', 'view')) THEN
    RAISE EXCEPTION 'not_authorized_provisioning_tasks' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
  SELECT o.id, o.application_id, a.application_number, o.task_key, o.status, o.attempts, o.max_attempts,
         o.last_error, o.last_attempt_at, o.next_attempt_at, o.succeeded_at, o.created_at,
         o.replay_count, o.replayed_at, o.replay_note
    FROM public.licensing_provisioning_outbox o
    JOIN public.applications a ON a.id = o.application_id
   WHERE (_status IS NULL OR o.status = _status)
   ORDER BY (o.status = 'succeeded'), o.updated_at DESC, o.id
   LIMIT 500;
END; $function$;
REVOKE EXECUTE ON FUNCTION public.licensing_provisioning_task_list(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.licensing_provisioning_task_list(text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.licensing_provisioning_replay(_id uuid, _justification text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v public.licensing_provisioning_outbox;
BEGIN
  PERFORM public.integration_retry_assert_operator();
  IF length(btrim(coalesce(_justification,''))) < 5 THEN
    RAISE EXCEPTION 'justification_required' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v FROM public.licensing_provisioning_outbox WHERE id = _id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'provisioning_task_not_found' USING ERRCODE = 'P0002';
  END IF;
  IF v.status NOT IN ('dead_letter','failed') THEN
    RAISE EXCEPTION 'provisioning_task_not_replayable' USING ERRCODE = '22023';
  END IF;

  UPDATE public.licensing_provisioning_outbox
     SET status = 'pending', attempts = 0, next_attempt_at = now(),
         replay_count = replay_count + 1, replayed_at = now(), replayed_by = auth.uid(),
         replay_note = btrim(_justification), updated_at = now()
   WHERE id = _id;

  PERFORM public.log_compliance_audit(
    'OVERRIDE'::public.compliance_audit_action, 'licensing_provisioning_outbox', _id::text,
    jsonb_build_object('status', v.status, 'attempts', v.attempts, 'last_error', v.last_error),
    jsonb_build_object('status', 'pending', 'attempts', 0), btrim(_justification), NULL, NULL,
    jsonb_build_object('event','licensing.provisioning.replayed','task_key', v.task_key,
                       'application_id', v.application_id));
  RETURN jsonb_build_object('id', _id, 'status', 'pending');
END; $function$;
REVOKE EXECUTE ON FUNCTION public.licensing_provisioning_replay(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.licensing_provisioning_replay(uuid, text) TO authenticated, service_role;

-- A job left "processing" by a worker that stopped is picked up again after 10 minutes.
CREATE OR REPLACE FUNCTION public.licensing_provisioning_claim(_limit integer DEFAULT 10)
 RETURNS SETOF licensing_provisioning_outbox
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.licensing_provisioning_assert_worker();

  RETURN QUERY
  WITH due AS (
    SELECT id FROM public.licensing_provisioning_outbox
     WHERE attempts < max_attempts
       AND ((status IN ('pending','failed') AND next_attempt_at <= now())
            OR (status = 'processing' AND last_attempt_at < now() - interval '10 minutes'))
     ORDER BY next_attempt_at
     LIMIT GREATEST(COALESCE(_limit, 10), 1)
     FOR UPDATE SKIP LOCKED
  )
  UPDATE public.licensing_provisioning_outbox o
     SET status = 'processing',
         attempts = o.attempts + 1,
         last_attempt_at = now(),
         updated_at = now()
   WHERE o.id IN (SELECT id FROM due)
  RETURNING o.*;
END $function$;