# Modules 14–15 refresh reconciliation

The draft was reconciled onto main cbfead533c40 with the Lovable drafts plan, restore and verify commands. Verify reports `needs_review`, with no dropped paths; all four hand merges were reviewed.

- `.lovable/reviews/functional-tracker.md`: retained main's Module 19 run and appended the draft's two Modules 14–15 evidence sections. Historical counts and defect identifiers remain attributed to their original run, not silently combined.
- `roadmap.md`: retained main's Module 19 status and dependencies; restored the draft's completed complaint work and remaining dependencies.
- `drizzle/AGENTS.md`: retained main's three worker/assignment/replay rules and appended both complaint integrity/scope rules.
- `src/integrations/supabase/types.ts`: preserved main's current generator format and all main additions; restored the five new complaint function definitions. Intentionally omitted stale draft generator churn (removal of internal metadata/computed-field declarations and broad JSON/nullability changes), superseded by main's generated definitions.
- Main migrations and snapshots 0288–0294 are byte-identical to main. Draft migrations 0295–0297 and their snapshots remain byte-identical to the pre-refresh tip; the journal keeps main's exact prefix and appends these three entries. Timestamps and snapshot links were verified; `drizzle-kit check` passes. No new renumbering was necessary.
- Restored all draft-only files, including screen fixes, tests, evidence, undo references, archived plans and the QA-B1 prerequisite snapshot. No example rows were added or moved to the app during this refresh.

## Checks after refresh

135 targeted tests passed across 12 complaint/enforcement files. The platform's latest type/build check reports build OK. Browser checks as the existing complaint officer and supervisor confirm closure history, named redress items, accessible review history and no fresh quality decisions on a closed case. Earlier 42/42 functional results are retained, not claimed as 42 freshly rerun cases. No enforcement actions or institution/complainant journeys were rerun.

An unrelated signed-out currency lookup returns 401 before sign-in; authenticated complaint checks pass. No access was widened to silence that response.

## Outstanding limitations retained

Institution/complainant account regression remains unverified. QA-B1 jurisdiction configuration is a separate app dependency; draft example configuration stays separate. Explicit enforcement view-all access still awaits the owner decision. The earlier potential acceptance warning on main's own My Work migration has not been cleared by acceptance testing; no acceptance was attempted.

No acceptance, publication or deployment. The refresh restores code and evidence; it does not promote isolated-draft PASS to main-environment PASS, reconcile other developers' independently numbered defect registers, or change workbook totals.
