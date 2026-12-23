# Module 16 (23 Dec 2026) - rollback notes

- 0285 `m16_sla_stage_warning_before_breach`: `DROP FUNCTION public.sla_stage_claim_warnings();` and redeploy `sla-escalation-sweep` from the previous commit. The widened event-type check may stay (it only allows the extra value `warned`).
- 0286 `m16_thread_owner_is_real_staff_and_due_date_future`: previous bodies of `assign_correspondence` and `correspondence_set_pending_response` are in the migration history (0281 era). Rolling back re-opens assignment to every staff account and accepts past deadlines - do not roll back without the owner.
- 0287 `m16_thread_deadline_notice_carries_due_date`: previous body of `correspondence_sla_sweep` (without the `due_at` key) is in the migration history.
- Secret `NOTIFICATION_WEBHOOK_SECRET` was created so signed delivery confirmations can be accepted. Removing it returns the endpoint to refusing everything.
- Functions redeployed: dispatch-notification-event, notification-retry, notification-delivery-webhook, sla-escalation-sweep.
