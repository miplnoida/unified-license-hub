Definitions as they were before migration 0105_prudential_detection, read from the draft database
on 2026-12-11 with pg_get_functiondef / pg_get_viewdef. rollback-0105.sql is assembled from these files.
  _prudential_canonical_detect_run.sql
  prudential_action_issue.sql
  trg_return_threshold_breach_notification.sql
  v_prudential_current_breaches.sql
New in 0105 (no "before"): prudential_threshold_level, prudential_sweep_targets,
prudential_breach_run_links, two guarded unique indexes, prudential_ewi_alerts.announced_run_key.
