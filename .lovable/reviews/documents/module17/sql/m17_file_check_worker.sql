-- Module 17 (DEF-E3-53, G05): uploaded files are checked on a schedule by the built-in content check
-- (owner decision 2026-12-23). Fail closed: only a positive verdict releases a file; a failed check
-- is retried with a growing delay and can be asked again by an authorised person.

CREATE TABLE public.file_scan_settings (
  id boolean PRIMARY KEY DEFAULT true CHECK (id),
  mode text NOT NULL DEFAULT 'builtin' CHECK (mode IN ('builtin','external')),
  reason text,
  updated_by uuid,
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.file_scan_settings TO authenticated;
GRANT ALL ON public.file_scan_settings TO service_role;
ALTER TABLE public.file_scan_settings ENABLE ROW LEVEL SECURITY;
CREATE POLICY file_scan_settings_staff_read ON public.file_scan_settings
  FOR SELECT TO authenticated USING (public.is_super_admin(auth.uid()) OR public.is_internal_staff(auth.uid()));
INSERT INTO public.file_scan_settings (id, mode, reason) VALUES (true, 'builtin', 'Owner decision 2026-12-23: built-in content check');

CREATE OR REPLACE FUNCTION public.file_scan_mode_set(_mode text, _reason text)
 RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _old text;
BEGIN
  IF NOT public.is_super_admin(auth.uid()) THEN
    RAISE EXCEPTION 'not_authorized: only a Super Administrator changes how files are checked' USING ERRCODE = '42501';
  END IF;
  IF _mode NOT IN ('builtin','external') THEN RAISE EXCEPTION 'invalid_mode' USING ERRCODE = '22023'; END IF;
  IF length(btrim(COALESCE(_reason,''))) < 10 THEN RAISE EXCEPTION 'reason_required' USING ERRCODE = '22023'; END IF;
  SELECT mode INTO _old FROM public.file_scan_settings WHERE id FOR UPDATE;
  UPDATE public.file_scan_settings SET mode = _mode, reason = btrim(_reason), updated_by = auth.uid(), updated_at = now() WHERE id;
  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata)
  VALUES (auth.uid(), 'file_scan_mode_changed', 'file_scan_settings', 'file_scan_settings',
          jsonb_build_object('mode', _old), jsonb_build_object('mode', _mode), jsonb_build_object('reason', btrim(_reason)));
  RETURN _mode;
END $function$;
REVOKE ALL ON FUNCTION public.file_scan_mode_set(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.file_scan_mode_set(text, text) TO authenticated, service_role;

-- Worker: claim waiting checks. A failed check waits 2, 4, 8... minutes before the next try;
-- (applies to the hourly safety run and to a re-check request); a check left "processing" for 10 minutes (worker died) is picked up again.
CREATE OR REPLACE FUNCTION public.file_scan_claim_jobs(_limit integer DEFAULT 20)
 RETURNS TABLE(id uuid, file_upload_id uuid, attempts integer)
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  RETURN QUERY
  WITH picked AS (
    SELECT j.id FROM public.job_queue j
     WHERE j.type = 'file_processing'
       AND ( (j.status = 'pending'
              AND (j.attempts = 0 OR j.updated_at <= now() - make_interval(mins => (power(2, LEAST(j.attempts, 6)))::int)))
          OR (j.status = 'processing' AND j.started_at <= now() - interval '10 minutes') )
       AND (j.payload ->> 'file_upload_id') ~ '^[0-9a-f-]{36}$'
     ORDER BY j.priority DESC, j.created_at
     LIMIT GREATEST(LEAST(COALESCE(_limit, 20), 50), 1)
     FOR UPDATE SKIP LOCKED
  )
  UPDATE public.job_queue j
     SET status = 'processing', started_at = now(), updated_at = now()
    FROM picked WHERE j.id = picked.id
  RETURNING j.id, (j.payload ->> 'file_upload_id')::uuid, j.attempts;
END $function$;

CREATE OR REPLACE FUNCTION public.file_scan_finish_job(_job_id uuid, _ok boolean, _error text DEFAULT NULL)
 RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE j public.job_queue; _status text;
BEGIN
  SELECT * INTO j FROM public.job_queue WHERE id = _job_id AND type = 'file_processing' FOR UPDATE;
  IF j.id IS NULL THEN RETURN NULL; END IF;
  IF _ok THEN
    _status := 'completed';
  ELSE
    _status := CASE WHEN j.attempts + 1 >= j.max_attempts THEN 'failed' ELSE 'pending' END;
  END IF;
  UPDATE public.job_queue
     SET status = _status, attempts = j.attempts + 1, last_error = CASE WHEN _ok THEN NULL ELSE left(COALESCE(_error,'check failed'), 500) END,
         completed_at = CASE WHEN _ok THEN now() ELSE NULL END, updated_at = now()
   WHERE id = _job_id;
  RETURN _status;
END $function$;

REVOKE ALL ON FUNCTION public.file_scan_claim_jobs(integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.file_scan_finish_job(uuid, boolean, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.file_scan_claim_jobs(integer) TO service_role;
GRANT EXECUTE ON FUNCTION public.file_scan_finish_job(uuid, boolean, text) TO service_role;

-- An authorised person asks for a failed check to be run again (never for a quarantined file).
CREATE OR REPLACE FUNCTION public.file_upload_request_recheck(_file_upload_id uuid, _reason text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _uid uuid := auth.uid(); f public.file_uploads;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501'; END IF;
  IF NOT (public.is_super_admin(_uid) OR public.has_permission(_uid, 'document_management', 'bulk_manage')) THEN
    RAISE EXCEPTION 'forbidden_action_recheck' USING ERRCODE = '42501';
  END IF;
  IF length(btrim(COALESCE(_reason,''))) < 5 THEN RAISE EXCEPTION 'reason_required' USING ERRCODE = '22023'; END IF;
  SELECT * INTO f FROM public.file_uploads WHERE id = _file_upload_id FOR UPDATE;
  IF f.id IS NULL THEN RAISE EXCEPTION 'file_upload_not_found' USING ERRCODE = 'PT404'; END IF;
  IF f.scan_status NOT IN ('scan_error','pending_scan','scanning') THEN
    RAISE EXCEPTION 'recheck_not_allowed: only a file whose check failed or is waiting can be checked again' USING ERRCODE = '22023';
  END IF;

  -- Close any earlier job for this file so exactly one waiting job exists.
  UPDATE public.job_queue SET status = 'failed', updated_at = now(),
         last_error = COALESCE(last_error, 'superseded by a new check request')
   WHERE type = 'file_processing' AND payload ->> 'file_upload_id' = _file_upload_id::text
     AND status IN ('pending','processing');

  IF f.scan_status <> 'pending_scan' THEN
    UPDATE public.file_uploads SET scan_status = 'pending_scan', scan_detail = NULL, updated_at = now() WHERE id = _file_upload_id;
    INSERT INTO public.file_upload_scan_events (file_upload_id, from_status, to_status, provider, detail, actor_id)
    VALUES (_file_upload_id, f.scan_status, 'pending_scan', NULL, 'Check requested again: ' || btrim(_reason), _uid);
  END IF;
  INSERT INTO public.job_queue (type, payload, status, priority, attempts, max_attempts)
  VALUES ('file_processing', jsonb_build_object('file_upload_id', _file_upload_id, 'operation', 'malware_scan'), 'pending', 5, 0, 3)
  ON CONFLICT DO NOTHING;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, old_value, new_value, metadata)
  VALUES (_uid, 'file_scan_recheck_requested', 'file_upload', _file_upload_id::text,
          jsonb_build_object('scan_status', f.scan_status), jsonb_build_object('scan_status', 'pending_scan'),
          jsonb_build_object('reason', btrim(_reason)));
  RETURN jsonb_build_object('file_upload_id', _file_upload_id, 'scan_status', 'pending_scan');
END $function$;
REVOKE ALL ON FUNCTION public.file_upload_request_recheck(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.file_upload_request_recheck(uuid, text) TO authenticated, service_role;

-- Waiting files that never got a job (uploaded before the queue rule existed).
INSERT INTO public.job_queue (type, payload, status, priority, attempts, max_attempts)
SELECT 'file_processing', jsonb_build_object('file_upload_id', f.id, 'operation', 'malware_scan'), 'pending', 0, 0, 3
  FROM public.file_uploads f
 WHERE f.scan_status = 'pending_scan'
   AND NOT EXISTS (SELECT 1 FROM public.job_queue j WHERE j.type = 'file_processing' AND j.payload ->> 'file_upload_id' = f.id::text)
ON CONFLICT DO NOTHING;

-- A new upload wakes the checker at once (no polling); the request is sent when the upload commits.
CREATE OR REPLACE FUNCTION public.file_upload_enqueue_scan()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.scan_status IS DISTINCT FROM 'pending_scan' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.scan_status IS NOT DISTINCT FROM NEW.scan_status THEN RETURN NEW; END IF;
  INSERT INTO public.job_queue (type,payload,status,priority,attempts,max_attempts)
  VALUES ('file_processing',jsonb_build_object('file_upload_id',NEW.id,'operation','malware_scan'),'pending',0,0,3)
  ON CONFLICT DO NOTHING;
  BEGIN
    PERFORM public.worker_kick('file-scan-worker');
  EXCEPTION WHEN OTHERS THEN
    NULL; -- the hourly safety run picks the file up
  END;
  RETURN NEW;
END;
$function$;

-- Hourly safety run only: picks up checks whose wake-up was lost or whose worker died.
SELECT cron.schedule('file-scan-worker-hourly', '34 * * * *', $$select public.worker_kick('file-scan-worker');$$);
