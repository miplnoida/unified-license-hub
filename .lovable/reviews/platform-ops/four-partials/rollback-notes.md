# Four partial cases run (23 Dec 2026) - rollback notes

- 0315 `fp_dashboard_metrics()` (read-only, caller-scoped). Rollback: restore the six list reads in `src/hooks/useFpaDashboardMetrics.ts` from commit 7239e4a2a, then drop the function. No rows changed.
- 0316 `sla_stage_claim_step_escalations()` + event `workflow.step_escalation` (in-app only). Rollback: remove step "1b" from `supabase/functions/sla-escalation-sweep/index.ts` and redeploy, set the event config inactive, revoke and drop the function. Stage events already written stay as history.
- Step escalation is not retroactive: only stages whose escalation moment is on or after 2026-12-23 00:00 UTC.
- Release rollback rehearsal: screens only (`src`, `vite.config.ts`) restored to the 08:23 UTC release (256dffd5f), published, checked, then restored to the current version and published again. Database and background functions are never rolled back by a release rollback.
