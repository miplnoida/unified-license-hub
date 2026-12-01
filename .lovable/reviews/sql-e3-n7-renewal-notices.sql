-- Approved by owner 2026-12-01 11:28 IST (E3 continuation plan)
UPDATE public.notification_dispatch_log
   SET error_details = jsonb_build_object(
         'reason','qa_origin_email_withheld_e3_n7',
         'e3_n7_original', jsonb_build_object(
           'status', status, 'error', error, 'error_details', error_details,
           'communication_state', communication_state, 'failure_category', failure_category,
           'attempts', attempts, 'retry_count', retry_count, 'poisoned', poisoned,
           'next_attempt_at', next_attempt_at, 'failed_at', failed_at,
           'last_attempt_at', last_attempt_at, 'claimed_at', claimed_at, 'claimed_by', claimed_by)),
       status = 'skipped',
       error = 'qa_suppressed',
       communication_state = 'SUPPRESSED',
       next_attempt_at = NULL,
       claimed_at = NULL, claimed_by = NULL
 WHERE event_key = 'license.renewal_requested'
   AND entity_id = 'b69c4767-20c8-4d19-b314-e4e324ab3c81'
   AND channel = 'email'
   AND status = 'failed'
   AND sent_at IS NULL
   AND created_at >= '2026-12-01 05:44:00+00'
   AND created_at <  '2026-12-01 05:45:00+00';
-- expected: exactly 9 rows; stop if the count differs
