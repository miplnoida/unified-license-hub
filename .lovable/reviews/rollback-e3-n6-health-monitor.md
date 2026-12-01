# Rollback — E3-N6 / E3-N6b and DEF-E3-08 function changes (2026-12-01)

Prior source: commit `171673e30`.

Changed files
- `supabase/functions/notification-system-health-monitor/index.ts` + new `classify.ts`, `classify_test.ts` — failed rows are classified; only genuine rows feed the SMTP/SMS thresholds; run reports `{genuine, qa_excluded, unclassified}`.
- `supabase/functions/_shared/qa-suppression.ts` — ids that are `notification_dispatch_log.id` are expanded to that row's entity/payload ids (covers `system_health.dispatch_failure_repeated`).
- `supabase/functions/dispatch-notification-event/index.ts` — a declared token used only inside its own `{{#token}}…{{/token}}` section is optional (DEF-E3-08).

To undo
1. `git restore --source=171673e30 -- supabase/functions/notification-system-health-monitor supabase/functions/_shared/qa-suppression.ts supabase/functions/dispatch-notification-event/index.ts` and delete `classify.ts`, `classify_test.ts`.
2. Redeploy `notification-system-health-monitor`, `dispatch-notification-event`, `send-notification`.
3. Database rule: run `.lovable/reviews/sql-e3-def08-receipt-number.rollback.sql` as a migration.

Note: undoing step 1–2 also removes E3-N5 only if qa-suppression is restored further back; `171673e30` already contains E3-N5.
