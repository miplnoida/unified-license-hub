## Technical details

- **History:** 394 applied entries, no findings. Live is at 331 entries (newest `1798112250591`), matching this branch's 0000–0330.
- **Catalogue comparison, live → draft:** tables +1, columns +7, constraints +6, indexes +1, triggers +89, policies +365 (all `RESTRICTIVE`) and 11 changed, functions +99 and 190 changed, 7 functions with `authenticated` execute removed. No public object is missing.
- **Overlapping routines:** `perform_final_workflow_approval`, `license_lifecycle_action`, `license_adverse_matter_case` each differ from live by one added scope check.
- **Direct row changes in 0331–0393:** `staff_portfolios.coverage_mode` (live expectation: 28 rows `listed`, 1 row `all`, `updated_at` bumped) and the rows of the new `staff_function_routine` table. Both are asserted explicitly; all other table fingerprints must be identical.
- **Rehearsal:** one SQL file passed to `lov_database--migration` through `source_path`, ending in `RAISE EXCEPTION` with the comparison report, so the transaction and its journal entry are discarded. History and data fingerprints are compared again afterwards. Rollback SQL is generated from the live definitions and kept as the rollback script.
- **AML/CFT candidate:** `supervisory_plan_eligible_officers(_entity_id)` now requires prudential scope and receives no domain, while `PlanActivitiesPanel` calls it for every plan. Finding-owner rules already exempt AML/CFT.
- **Staff impact script:** SELECT-only and inlines the new rules, because they don't exist on live yet. Institution and licence links are simplified, so results are checked against the real functions in this draft.
- **Tracking:** the first build step records these tasks in `roadmap.md`.
