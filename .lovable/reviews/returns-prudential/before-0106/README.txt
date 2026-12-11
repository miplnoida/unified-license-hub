Routine bodies exactly as they were before migration 0106_prudential_actions_plans_stress (Fix 7),
read from the draft database with pg_get_functiondef on 2026-12-11. rollback-0106.sql restores them.
New in 0106 (no "before"): prudential_action_close_check, prudential_stress_event_acknowledgers,
the two client write guard triggers, prudential_action_reminders, two columns on prudential_stress_events.
