# Changes made on approval

These replace the matching points in the earlier sections.

## Order of work
1. Finish Fix 8 first: `verify-fix08.sql` (read-only Section 0, rolled-back Section 1), fixtures, `rollback-0107.sql`, review note with follow-ups, browser journeys with separate author, reviewer and approver, the portal-user refusal test, typecheck, full unit run against the baseline of 9 failures in 3 files, and the rules in `drizzle/AGENTS.md`. Commit.
2. Then build Fix 9.

## 1. No change in judgement on acceptance
- Versions published before this fix (`scope_recorded = false`) are resolved exactly as today, including filling an empty version value from the threshold row and using the row's sector.
- Whole-version values and the version's own sector are used only for versions published after this fix (`scope_recorded = true`).
- Consequence to be aware of: while a threshold's version in force is an old one with an empty value, an unpublished edit to that same value on the row would still show through. To stop that without changing any judgement, the first save after this fix on such a threshold is refused until its current values are published once by a different person (same `PUBLISH_FIRST` step as point 2). Nothing in force changes at that publication because the values are the ones already used.
- Section 0 adds: thresholds whose version in force has empty values filled from the row, with the value used for each.

## 2. Thresholds with no version
- They are treated as having unpublished changes, so they can be published once without an edit; until then they keep working from the row as today.
- Who may publish: a `prudential_supervision.manage_config` holder other than the recorded last changer; where none is recorded, anyone other than the person in the threshold's latest audit entry; where there is no audit entry, any `manage_config` holder.
- The same fallback applies to any threshold with no recorded changer.

## 3. Archive needs a second person
- Archive no longer switches the threshold off. It records an archive request against the person who asked; the threshold keeps working unchanged.
- A different person confirms it with Publish, choosing today or a later date. The threshold and its open version then end on that date; from the following day it is no longer used. With today's date it shows as Archived at once; with a later date it shows "Archiving on <date>" and keeps working until then.
- A pending archive can be withdrawn by saving the threshold again (which replaces the request with an ordinary unpublished change) — still nothing takes effect without publication.
- Archive and Delete become `GuardedButton` on `prudential_supervision.manage_config`.
- Technical: new nullable `pending_action text` on `prudential_thresholds` (`change`, `rollback`, `restore`, `archive`), set by the preparing routine and cleared by publish; `archive_prudential_threshold` only stamps it with `last_changed_by/at`; `publish_prudential_threshold` branches on it (archive: set `effective_to` on the row and the open version, `is_active = false` when the date is today, no new version; otherwise as planned). Audit `THRESHOLD_ARCHIVE_PREPARED` / `THRESHOLD_ARCHIVED` with requester, confirmer and date. A threshold with a reached `effective_to` is shown as Archived by the screen even if `is_active` is still true; the resolver already excludes it by date.

## 4. Overlapping existing versions
- Resolution always picks one version: latest `effective_from`, then highest version number, in `prudential_resolve_threshold`, the upper-value lookup in detection and the new `prudential_thresholds_published_as_of`. This is the order used today, now stated once and tested with an overlapping pair.
- Section 0 lists every threshold with overlapping versions and which version wins for each overlapped period; the review note carries that list. No existing version is corrected.

## Tests added
- An old version with an empty value resolves exactly as before the migration (before/after comparison for every threshold in the draft, rolled back).
- A no-version threshold: publish refused for the person in the latest audit entry, allowed for another holder.
- Archive: requester refused at publish; another person confirms; past date refused; threshold still judged between request and confirmation; future-dated archive still judged until the date.
- Overlapping versions: the same version wins on repeated runs.
