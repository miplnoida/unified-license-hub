-- DEF-E4-04: an email whose sending call never answered stayed "processing" for ever.
-- Recent ones become retryable; older ones are closed as not sent, because sending an
-- out-of-date notice weeks later would mislead its reader.
CREATE INDEX IF NOT EXISTS notification_dispatch_log_unfinished_email_idx
  ON public.notification_dispatch_log (created_at) WHERE channel = 'email' AND status = 'processing';

CREATE OR REPLACE FUNCTION public.close_unfinished_emails()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE n integer;
BEGIN
  WITH stalled AS (
    SELECT id FROM public.notification_dispatch_log
     WHERE channel = 'email' AND status = 'processing'
       AND sent_at IS NULL AND provider_message_id IS NULL
       AND created_at < now() - interval '30 minutes'
       AND COALESCE(claimed_at, last_attempt_at, created_at) < now() - interval '30 minutes'
     ORDER BY created_at LIMIT 500
     FOR UPDATE SKIP LOCKED
  )
  UPDATE public.notification_dispatch_log l
     SET status = CASE WHEN l.created_at < now() - interval '24 hours' THEN 'skipped' ELSE 'failed' END,
         error = CASE WHEN l.created_at < now() - interval '24 hours' THEN 'not_sent_out_of_date' ELSE 'send_not_completed' END,
         error_details = jsonb_build_object('reason', 'no_answer_from_sending_service', 'channel', 'email'),
         attempts = GREATEST(COALESCE(l.attempts, 0), 1),
         next_attempt_at = CASE WHEN l.created_at < now() - interval '24 hours' THEN NULL ELSE now() END,
         last_attempt_at = now(), claimed_at = NULL, claimed_by = NULL
    FROM stalled s WHERE l.id = s.id;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END; $function$;
REVOKE EXECUTE ON FUNCTION public.close_unfinished_emails() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.close_unfinished_emails() TO service_role;

CREATE OR REPLACE FUNCTION public.claim_email_retry_batch(_limit integer DEFAULT 25, _worker text DEFAULT NULL::text)
 RETURNS SETOF notification_dispatch_log
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  PERFORM public.close_unfinished_emails();
  RETURN QUERY
  WITH claimed AS (
    SELECT id
      FROM public.notification_dispatch_log
     WHERE channel = 'email'
       AND status = 'failed'
       AND poisoned = false
       AND attempts < 5
       AND recipient_email IS NOT NULL
       AND COALESCE(error, '') NOT IN ('no_email', 'recipient_preference_opted_out', 'deferred_to_digest')
       AND COALESCE(error, '') NOT LIKE 'unresolved_required_placeholder%'
       AND COALESCE(error, '') !~* 'no such user|mailbox unavailable|recipient rejected|smtp authentication failed'
       AND (next_attempt_at IS NULL OR next_attempt_at <= now())
       AND (claimed_at IS NULL OR claimed_at < now() - interval '10 minutes')
     ORDER BY created_at
     LIMIT GREATEST(1, COALESCE(_limit, 25))
     FOR UPDATE SKIP LOCKED
  )
  UPDATE public.notification_dispatch_log l
     SET status = 'processing',
         claimed_at = now(),
         claimed_by = _worker
    FROM claimed c
   WHERE l.id = c.id
  RETURNING l.*;
END; $function$;

-- A saved review comment is internal: the applicant is not told its text or its author.
UPDATE public.notification_event_configs
   SET recipient_rules = (SELECT COALESCE(jsonb_agg(r), '[]'::jsonb) FROM jsonb_array_elements(recipient_rules) r WHERE r->>'type' <> 'applicant')
 WHERE event_key = 'application.comment_saved' AND jsonb_typeof(recipient_rules) = 'array';

-- Only the sending job may take emails for sending; a signed-in user could read their contents.
REVOKE EXECUTE ON FUNCTION public.claim_email_retry_batch(integer, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_email_retry_batch(integer, text) TO service_role;
