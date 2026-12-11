# Technical details

## Migration `0105_prudential_detection` (CREATE OR REPLACE, grants kept; before-bodies saved under `before-0105/`)

- New `prudential_threshold_level(_comparator, _value, _warn, _breach, _upper) returns text` — immutable, no table access; mirrors `evaluate-return-prudential` lines 346–368. Execute: service_role only (called inside definer routines).
- `_prudential_canonical_detect_run`:
  - upper value read from `prudential_threshold_versions` / `prudential_thresholds` by `th.threshold_id` and period end (`prudential_resolve_threshold` signature untouched); added to evidence and evaluations.
  - level from `prudential_threshold_level`.
  - PRU-17: after loading the version, if another version of the same filing is `ACCEPTED` and this one is not → `RAISE` "A2: filing has an accepted version; only the accepted version is evaluated" (the acceptance trigger passes the accepted version, unaffected).
  - PRU-12: before insert, look for a current row of the same version with identical (metric, level, value, threshold_value, comparator, threshold_version). If found → add a link row only; else insert the breach plus its link. Counters `breaches_created` / `warnings_created` count new rows only; `result` gains `carried_forward`.
  - PRU-18: after a new `breach` insert, insert into `prudential_escalations` (`related_type='breach'`, `related_id=<breach id>`, `escalation_type='threshold_breach'`, priority high, evidence, `created_by` = actor or null) unless an open/under-review one exists for the same entity + reporting period + metric (kept in evidence). Audit entry written like the Fix 3 late-return escalation.
  - `engine_version` → `a2.canonical.v2` on new runs and evidence.
- `prudential_escalations_related_type_check` widened to include `'breach'` (additive). Unique partial index `(related_id) WHERE related_type='breach' AND escalation_type='threshold_breach'`.
- Unique partial index on `prudential_actions (source_type, source_id) WHERE source_id IS NOT NULL AND source_type IN ('return_breach','ewi_alert') AND status NOT IN ('completed','waived','cancelled')`. `prudential_action_issue` checks first for those two source types and raises a clear message (23505) naming the existing action reference.
- `trg_return_threshold_breach_notification`: early-warning condition adds `risk_level = 'amber'` and `level = 'warn'`; nothing else changes.
- New `prudential_sweep_targets(_after uuid, _limit int)` → `(entity_id, return_filing_version_id)` keyset-paged by institution id; version = ACCEPTED version of the latest period (by `period_end`, then version number) with an accepted, non-withdrawn filing; null when none. Service_role only.
- Carry forward: new table `prudential_breach_run_links (breach_id, run_id, seen_at)`, unique `(breach_id, run_id)`, RLS on, select policy mirroring the breach read rule through the breach row, no client insert/update/delete grants. `tg_rtb_no_update` untouched. Engine inserts a link for each new breach and for each identical breach found again. `v_prudential_current_breaches` (CREATE OR REPLACE, same columns) and the engine's repeated-breach query treat a breach as current when it is linked to the latest run of its version, or (no links, pre-fix rows) its own run is the latest.

## Edge functions

- `prudential-monitoring-sweep`: loop `prudential_sweep_targets` pages of 500 (single `entity_id` filter kept); counts `skipped_no_accepted`; checks `error` and `data.ok`/`data.failed` from `risk-score-recompute`; final status `failed` when `failed + recompute_failed > 0`, with counts and errors in `metadata` and `error`; response `ok:false` in that case (HTTP 200 as per project convention).
- `risk-score-recompute`: breach count = `v_prudential_current_breaches` where `entity_id = eid`, `level = 'breach'`, `acknowledged_at is null`; legacy-return lookup for breaches removed; upsert errors collected into `failed`/`errors`, `ok:false` when any.
- `evaluate-prudential-early-warnings`: read `prudential_ewi_alerts` (`status='open'`, `severity='critical'`) with institution name/regulator; once-per-run via an announcement marker keyed (alert id, detection run id — or executed-at for legacy alerts without a run); count a send only when the invoke returns no error and the body reports success; log `failed` when any send failed. Payload keys kept where they exist (`licensee_id`, `licensee_name`, `regulator_id`), `ratio_key` = alert metric.
- Marker: nullable `announced_run_key text` on `prudential_ewi_alerts` (additive), written only after a confirmed send.

## Frontend

- No new buttons. `PrudentialEngineOperations` / dashboard run summary shows the failed status and new counts only if it already renders the summary fields (read first; text only).

## Files

- `.lovable/reviews/returns-prudential/fix-06-prudential-detection.md`, `rollback-0105.sql`, `before-0105/`, `fix-06-fixtures.sql`, `verify-fix06.sql` (Section 0 read-only pre-acceptance queries; Section 1 rolled-back checks) and its output.
- Unit test for the comparator mirror if a browser-side copy is needed; otherwise server checks only.
- Typecheck + full unit run compared with the 9-failure baseline.

## Rollback

Restores the previous routine bodies, view, notice trigger and constraint; drops the new helpers, indexes and the link list. No breach, escalation, alert or action row is deleted.
