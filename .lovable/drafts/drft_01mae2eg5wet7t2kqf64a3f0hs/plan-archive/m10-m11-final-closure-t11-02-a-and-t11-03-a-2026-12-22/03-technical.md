# Technical details

- New migrations continue from 0188 via the migration tool; `drizzle/migrations/meta/_journal.json` on main is compared first.
- T11-02-A: verify in the first minutes whether question scope comes from a server routine or is computed in the workspace. The fix belongs in the server routine that feeds question scope, readiness and `supervisory_calc_explain_internal`, reading materiality from the pinned component (never current active config). Responses are retained; only applicability changes.
- T11-03-A: enforcement in `supervisory_assessment_fact_set` / `_fact_override` against the pinned source binding (source kind, reference, version, evidence id owned by the same entity). Manual entry allowed only when the pinned configuration permits it; officer, reason and timestamp stored. Whether an unbound fact also needs a reference follows the same rule: provenance is always recorded.
- DEF-M11-10: header button in the assessment workspace switched from the legacy transition to the governed submit command used by the Review & decision form; no change to approval authority.
- Supervisory action: existing review command and `my_supervisory_actions`, `par_read`, `pae_read` from 0184/0185; no policy widened.
- Tests: `src/test/m10m11RulesMigration.test.ts`, `scripts/verify-m10-m11-rules.sql`; browser scripts under `/tmp/browser/m1011/`, copied to `.lovable/reviews/m10-m11/` at close-out.
- Client edits stay inside the AML assessment workspace components and their hooks.
