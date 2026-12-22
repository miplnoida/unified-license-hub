## Technical details

- Update via `drafts--refresh`; conflicts expected only in `drizzle/migrations/meta/_journal.json`, `meta/0180..0190_snapshot.json`, `src/integrations/supabase/types.ts`, `drizzle/AGENTS.md`, `roadmap.md`, `.lovable/reviews/functional-tracker.md`.
- Repair per the draft migration-history procedure: main's entries, SQL and snapshots byte-exact; draft entries appended with `idx` 193-203; `.sql` and `meta/NNNN_snapshot.json` renamed in the same command as the journal edit; first draft snapshot `prevId` = main's 0192 snapshot `id`, then chained. `when` values unchanged (1797917265117 .. 1797922541175, all above main's 1797916659324), so rows in `drizzle.__drizzle_migrations` still match and nothing re-runs.
- `bunx drizzle-kit check` must exit 0 with no warnings other than main-vs-main timestamp order.
- Main's 0180-0192 have `when` below the draft database's newest applied `created_at` (1797922541175) and would be skipped: `lov_database--migration_history` inspect, then the offered repair; verify presence of their objects by read query afterwards.
- Overlap check already done on `CREATE [OR REPLACE] FUNCTION` / `CREATE|DROP|ALTER POLICY` names: 10 on main, 25 in the draft, none shared. Re-run after the update, adding triggers and tables touched by `ALTER TABLE`.
- Source rule (0189 -> 0202): adds nullable `source_version`, `evidence_id` to `supervisory_assessment_fact`; enforcement only in `supervisory_assessment_fact_set` and readiness for non-final states. Confirm approve/publish/read paths of `approved`, `published`, `superseded` rows do not call the new checks.
- Tests: `src/test/m10m11RulesMigration.test.ts` (file-name references updated), `src/test/supervisoryMethodologyAdminUi.test.tsx`, main's new post-licence tests, `scripts/verify-m10-m11-rules.sql`; vitest with `--maxWorkers=2`.
- Browser scripts under `/tmp/browser/m1011-merge/`, copied to `.lovable/reviews/m10-m11/` at close-out.
