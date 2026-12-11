> Note 2026-12-11: migration numbers 0110 and 0111 were taken by Fix 10. Fix 9's migration takes the next free number when it is built; the saved bodies stay under `before-0110/`.

# Fix 9 of 12 — Prudential thresholds: where the work stopped (2026-12-11)

Nothing of Fix 9 is applied. No threshold, version, routine, screen or backend function has changed.

## Done
- Plan approved (archived under `.lovable/drafts/.../plan-archive/fix-9-of-12-prudential-thresholds-pru-14-pru-29-2026-12-11`).
- Current routine bodies, triggers and the two write rules saved in `before-0110/`.
- Migration drafted, NOT applied and NOT yet run once: `fix-09-migration-draft-NOT-APPLIED.sql`. Next free number is 0110 (0109 was used by the Fix 8 correction).

## Design in the draft (differs from the approved plan in two points - confirm before applying)
1. Unpublished work is kept in a separate staff-only list (`prudential_threshold_pending`) instead of on the threshold itself. The threshold keeps showing what is published, so no unpublished value can reach detection, the return evaluation or an institution that can read thresholds. Because of this, the planned "publish first" refusal before editing an older threshold is not needed and is not in the draft; a threshold with no version can still be published once by a different person.
2. Older versions keep today's resolution through a frozen image of the threshold (`legacy_fill`) taken at its first publication under the new rule, so later publications cannot change how earlier periods are judged.

## Remaining
- Apply the migration through the migration tool; then a second migration restating `_prudential_canonical_detect_run` in full with its upper-value lookup taken from `prudential_threshold_in_force`, diffed against `before-0110/`.
- `evaluate-return-prudential`: read thresholds through `prudential_thresholds_published_as_of`; redeploy.
- Screen: note text, publish dialog with date, status column, remove the Active switch, `GuardedButton` (`prudential_supervision.manage_config`) on Add, Save, Publish, Rollback, Restore, Archive, Delete; `src/lib/prudentialThresholdRules.ts` + tests.
- `verify-fix09.sql` (Section 0 read-only; Section 1 rolled back), fixtures, `rollback-0110.sql`, review note, rule in `drizzle/AGENTS.md`.
- Browser test: user A edits and tries to publish (refused); user B publishes with today's date; a past date is refused.
- Typecheck and full unit run against the baseline of 9 failures in 3 files.
