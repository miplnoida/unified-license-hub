SELECT cron.unschedule('file-scan-worker-hourly');
DROP FUNCTION IF EXISTS public.file_upload_request_recheck(uuid, text);
DROP FUNCTION IF EXISTS public.file_scan_finish_job(uuid, boolean, text);
DROP FUNCTION IF EXISTS public.file_scan_claim_jobs(integer);
DROP FUNCTION IF EXISTS public.file_scan_mode_set(text, text);
DROP TABLE IF EXISTS public.file_scan_settings;
-- Files already released by the built-in check keep their verdict; to return them to waiting:
-- UPDATE file_uploads SET scan_status='pending_scan' WHERE scan_provider='built-in-content-check';
-- Restore the enqueue trigger function without the wake-up:
CREATE OR REPLACE FUNCTION public.file_upload_enqueue_scan() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $f$
BEGIN
  IF NEW.scan_status IS DISTINCT FROM 'pending_scan' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.scan_status IS NOT DISTINCT FROM NEW.scan_status THEN RETURN NEW; END IF;
  INSERT INTO public.job_queue (type,payload,status,priority,attempts,max_attempts)
  VALUES ('file_processing',jsonb_build_object('file_upload_id',NEW.id,'operation','malware_scan'),'pending',0,0,3)
  ON CONFLICT DO NOTHING;
  RETURN NEW;
END; $f$;
