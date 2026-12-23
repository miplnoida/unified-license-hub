# Four partial cases run (23 Dec 2026) - rollback notes

- 0315 `fp_dashboard_metrics()` (read-only, caller-scoped). Rollback: restore the six list reads in `src/hooks/useFpaDashboardMetrics.ts` from commit 7239e4a2a, then drop the function. No rows changed.
- 0316 `sla_stage_claim_step_escalations()` + event `workflow.step_escalation` (in-app only). Rollback: remove step "1b" from `supabase/functions/sla-escalation-sweep/index.ts` and redeploy, set the event config inactive, revoke and drop the function. Stage events already written stay as history.
- Step escalation is not retroactive: only stages whose escalation moment is on or after 2026-12-23 00:00 UTC.
- Release rollback rehearsal: screens only (`src`, `vite.config.ts`) restored to the 08:23 UTC release (256dffd5f), published, checked, then restored to the current version and published again. Database and background functions are never rolled back by a release rollback.

## Rollback rehearsal timeline (23 Dec 2026, UTC, owner approved 10:49)
- 11:09:47 current version live (commit 2853a4d70), checked.
- 11:11:06 rollback publish requested (commit 6434482e5 = screens of the 08:23 release 256dffd5f); live 11:12:43 (1 min 37 s). Stylesheet fingerprint identical to the 08:23 release; newer pages absent; main screens and an application record opened against today's database with no server errors.
- 11:13:55 current version publish requested (commit 44ac759c4, identical to 2853a4d70); live 11:15:32; checked.
- Record counts identical throughout: 106 applications, 128 licences, 97 institutions.
- Lesson: restoring `src` to an older release also removes `.lovable/mcp/manifest.json`; restore it with the roll-forward.

- 0317 narrows the no-retroactive rule to the stage's own due time (on or after 2026-12-23 00:00 UTC). `workflow.step_escalation` is a server-only event in `dispatch-notification-event` (independent review, 2 High findings fixed).
