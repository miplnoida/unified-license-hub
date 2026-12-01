-- Approved by owner 2026-12-01 11:28 IST (E3 continuation plan)
UPDATE public.notification_dispatch_log
   SET status = error_details->'e3_n7_original'->>'status',
       error  = error_details->'e3_n7_original'->>'error',
       communication_state = (error_details->'e3_n7_original'->>'communication_state')::communication_state,
       error_details = (error_details->'e3_n7_original'->'error_details')
                       || jsonb_build_object('e3_n7_retry_hold', true),
       poisoned = true,          -- excluded from the automatic retry
       next_attempt_at = NULL
 WHERE event_key = 'license.renewal_requested'
   AND entity_id = 'b69c4767-20c8-4d19-b314-e4e324ab3c81'
   AND channel = 'email'
   AND error_details->>'reason' = 'qa_origin_email_withheld_e3_n7';
