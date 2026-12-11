# Technical details

## Migration `0109_prudential_threshold_publication` (next free number; journal + snapshot via the migration tool)

Saved first: current bodies of every replaced routine under `.lovable/reviews/returns-prudential/before-0109/`.

**Columns (all nullable / defaulted, no backfill of business values)**
- `prudential_thresholds`: `last_changed_by uuid`, `last_changed_at timestamptz`, `has_unpublished_changes boolean default false`, `first_published_at timestamptz`.
- `prudential_threshold_versions`: `sector_id uuid`, `return_type_id uuid`, `scope_recorded boolean default false` (existing versions stay false and keep using the row's scope, exactly as today).

**Triggers**
- Drop `prudential_threshold_autoversion_ins` / `_upd` (function kept for rollback).
- New `trg_prudential_thresholds_write_guard` and `trg_prudential_threshold_versions_write_guard` (BEFORE INSERT/UPDATE/DELETE): pass only for `service_role` or when the transaction-local marker `app.prudential_threshold_command` is set by a governed routine; same pattern as the Fix 7 guards. `prudential_appendonly_guard` on versions is left as is.
- Drop policies `prudential_thresholds_write` and `prudential_threshold_versions_write`; read policies untouched.

**Routines (CREATE OR REPLACE, same signatures, grants kept)**
- `prudential_threshold_save`: key-present-with-null clears (`_payload ? 'key'`); ignores `is_active` and `effective_from`; inserts with `is_active=false`; calls new `prudential_threshold_value_check(comparator, warn, breach, upper)`; refuses metric key / configuration change after first publication (`IDENTITY_LOCKED`) and edits of a never-versioned active legacy row (`PUBLISH_FIRST`); stamps `last_changed_by/at`, sets `has_unpublished_changes`.
- `publish_prudential_threshold(_threshold_id, _effective_from)`: `enforce_permission('prudential_supervision','manage_config')`; row lock; refusal codes `NOTHING_TO_PUBLISH`, `SAME_PERSON` (`last_changed_by = auth.uid()`, no super-admin exemption; legacy rows with no recorded changer fall back to the latest `prudential_threshold_saved` / rollback audit actor), `EFFECTIVE_DATE_IN_PAST` (`< returns_local_today()`), `EFFECTIVE_DATE_BEFORE_LATEST_VERSION`, value check again; closes the open version at date − 1; inserts the version with scope; sets `is_active=true`, `first_published_at`, clears `has_unpublished_changes`; audit records changer, publisher and date.
- `prudential_threshold_delete`: refuse `PUBLISHED_CANNOT_DELETE` when any version exists; otherwise delete + audit as now.
- `archive_prudential_threshold`: behaviour unchanged; sets the command marker so the guard lets it through.
- `rollback_prudential_threshold`: copies the chosen version's values (and recorded scope) into the row, stamps `last_changed_by/at`, sets `has_unpublished_changes`; creates no version, changes no dates; return value stays an integer (the version rolled back to). Audit `THRESHOLD_ROLLBACK_PREPARED`.
- `restore_prudential_threshold`: clears the row's `effective_to`, keeps `is_active=false`, stamps `last_changed_by/at`, sets `has_unpublished_changes`; does not touch versions. Audit `THRESHOLD_RESTORE_PREPARED`. Publish then activates it and starts a new version.
- `prudential_resolve_threshold`: inner join to the version in force for `_as_of` (whole-version values, version scope when `scope_recorded`); fallback to the row only when the threshold has no version at all. `_prudential_canonical_detect_run`: upper value and snapshot from the same resolution. Restated in full and diffed against the saved body; signature and `service_role`-only grant unchanged.
- New `prudential_thresholds_published_as_of(_return_config_id uuid, _as_of date)` (service role only) for `evaluate-return-prudential`, which stops reading the editable row; function redeployed.
- `resolve_effective_threshold` and `rule_module_test`: no callers in `src/` or edge functions for the first; both left unchanged and noted in the review note.

## Frontend
- `src/lib/prudentialThresholdRules.ts`: status label, minimum publish date, refusal-code wording, comparator pre-check mirroring the server. Tests in `src/test/prudentialThresholdRules.test.ts`.
- `PrudentialThresholds.tsx`: note, publish dialog with date, status column, remove Active switch, `GuardedButton` (`prudential_supervision.manage_config`) on Add, Save, Publish.
- `usePrudentialConfig.ts` / `prudentialGovernedOps.ts`: send explicit nulls, add `prudentialThresholdPublish`, map refusals.

## Evidence
- `verify-fix09.sql`: Section 0 read-only (table rights for signed-in users in your app, thresholds with overlapping versions, thresholds with no version, thresholds whose working copy already differs from the open version); Section 1 rolled back.
- `rollback-0109.sql`, `before-0109/`, review note `fix-09-thresholds.md`, one rule in `drizzle/AGENTS.md`.
- Browser journey with two existing test personas holding `manage_config`; APIs only for the negative direct-write checks.
