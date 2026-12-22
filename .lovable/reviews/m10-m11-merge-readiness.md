# Refresh reconciliation update — 2026-12-22 07:42 UTC

The refreshed app advanced beyond the earlier notice: it now ends at **0198_rejection_in_app_notice** (main `54d80a9b06a5`). Its 199 migration entries, SQL files and snapshots are preserved byte-exact. The thirteen draft changes therefore occupy **0199–0211**, not 0197–0209. SQL bodies remain byte-exact to the pre-refresh tip; timestamps are 1797924731048–1797924731060 and snapshot links continue from main 0198.

| Pre-refresh draft migration | Current migration |
|---|---|
| `0197_return_form_field_linked_to_measure` | `0199_return_form_field_linked_to_measure` |
| `0198_assessment_policy_basis_matches_methodology` | `0200_assessment_policy_basis_matches_methodology` |
| `0199_calculation_setup_carried_to_new_methodology_version` | `0201_calculation_setup_carried_to_new_methodology_version` |
| `0200_methodology_activation_requires_independent_approval` | `0202_methodology_activation_requires_independent_approval` |
| `0201_institution_action_access_scoped_only` | `0203_institution_action_access_scoped_only` |
| `0202_institution_response_only_on_listed_actions` | `0204_institution_response_only_on_listed_actions` |
| `0203_methodology_new_version_carries_facts` | `0205_methodology_new_version_carries_facts` |
| `0204_scoring_copy_carries_fact_bands` | `0206_scoring_copy_carries_fact_bands` |
| `0205_excluded_factor_questions_not_applicable` | `0207_excluded_factor_questions_not_applicable` |
| `0206_aml_fact_provenance_required` | `0208_aml_fact_provenance_required` |
| `0207_aml_submit_always_opens_review_round` | `0209_aml_submit_always_opens_review_round` |
| `0208_legacy_aml_fact_sources_require_governed_correction` | `0210_legacy_aml_fact_sources_require_governed_correction` |
| `0209_restore_post_license_appointment_projection_after_refresh` | `0211_restore_post_license_appointment_projection_after_refresh` |

Shared tracker and roadmap contain both developers' changes. The journal keeps all main entries followed by the draft's original dependency order. Main snapshots 0197/0198 are retained unchanged; the displaced draft snapshots now occupy 0199/0200. All thirteen draft snapshots were relocated consistently. The preservation verifier flags only these 26 relocated SQL/snapshot paths; the tracker, roadmap and journal are deliberate hand merges. No functional work was discarded. Historical evidence and numbered working SQL copies below retain their original labels; this update and `migration-mapping.json` are authoritative.

No functions, policies, triggers, tables or indexes newly defined in main 0193–0198 are overwritten by draft 0199–0211. No frontend source path changed by both sides. The intentional post-licence restoration at 0211 repeats main 0192's three helper definitions and retains the static change-set implementation; it does not replace any of main 0193–0198's rules. Later draft definitions of carry-forward intentionally extend earlier ones with fact bands.

Migration integrity and preservation checks pass. Current targeted regression: **172 tests in 11 files PASS**, including the newly merged application display and institution header rules. The latest platform build check is clean. No full 45-case rerun or new browser certification was performed. The draft database still reports newest applied timestamp 1797923824564, so **replay of this latest journal is not confirmed**; acceptance readiness remains pending that replay. This turn changes code/history only, not database rows or schema. No acceptance, publication or deployment.

## Earlier merge-readiness evidence (historical; not a replay confirmation)

# Modules 10–11 merge readiness — 2026-12-22

## Status

Functional closure remains Prudential 21/21 and AML/CFT 24/24, based on the preserved earlier evidence. No full-suite rerun, fixture recreation, acceptance, publication or deployment occurred. The subsequent platform refresh rebuilt the isolated draft database and reset its data and auth users; this does not affect the app's data. Refreshed main: `604f85ed56714fd865edada33b5737b35d7ef54d`; last main migration: **0192**.

## Migration mapping

| Original draft migration | Reconciled migration |
|---|---|
| `0180_return_form_field_linked_to_measure` | `0193_return_form_field_linked_to_measure` |
| `0181_assessment_policy_basis_matches_methodology` | `0194_assessment_policy_basis_matches_methodology` |
| `0182_calculation_setup_carried_to_new_methodology_version` | `0195_calculation_setup_carried_to_new_methodology_version` |
| `0183_methodology_activation_requires_independent_approval` | `0196_methodology_activation_requires_independent_approval` |
| `0184_institution_action_access_scoped_only` | `0197_institution_action_access_scoped_only` |
| `0185_institution_response_only_on_listed_actions` | `0198_institution_response_only_on_listed_actions` |
| `0186_methodology_new_version_carries_facts` | `0199_methodology_new_version_carries_facts` |
| `0187_scoring_copy_carries_fact_bands` | `0200_scoring_copy_carries_fact_bands` |
| `0188_excluded_factor_questions_not_applicable` | `0201_excluded_factor_questions_not_applicable` |
| `0189_aml_fact_provenance_required` | `0202_aml_fact_provenance_required` |
| `0190_aml_submit_always_opens_review_round` | `0203_aml_submit_always_opens_review_round` |

All eleven SQL bodies remain byte-exact and in original dependency order. Main's 193 journal entries (0000–0192), SQL files and snapshots are byte-exact. Draft snapshots now occupy 0193–0203 and link from main's 0192 snapshot. After the platform reported skipped migrations, all thirteen draft timestamps (0193–0205) were advanced to 1797923824552–1797923824564, strictly greater than the reported newest applied timestamp 1797923824551. Filenames, SQL bodies and snapshots remain unchanged. The complete 206-entry journal is strictly time-ordered and its snapshot dependency chain passes. Drizzle integrity check passes without warnings; database replay is pending the queued refresh.

Two additive readiness repairs:
- **0204** blocks incomplete fact provenance at both submission and approval for working/review AML assessments. Approved/published/superseded history is excluded. No row changes.
- **0205** restores main 0192's post-licence appointment routines, which were absent in the isolated database because Drizzle skipped that older timestamp after draft changes had run. Main 0192 remains untouched; the repair carries the same rules and a static definition of `apply_entity_change_set`, avoiding dynamic rewriting. No appointment rows were changed.

## Conflict reconciliation and preservation

Hand-reconciled `.lovable/reviews/functional-tracker.md`, `roadmap.md`, `drizzle/AGENTS.md`, the migration journal and `src/integrations/supabase/types.ts`. Both developers' tracker/roadmap sections and architecture rules remain. Main's complete generated type definitions remain, with only seven new draft function definitions, two fact fields in Row/Insert/Update and the fact-evidence relationship added. No frontend source file was edited by both sides. Main 0180–0192 and draft 0193–0203 have no overlapping function or policy definitions.

The CLI preservation verifier flags exactly the eleven old SQL paths and eleven old snapshot paths as dropped: these are intentionally relocated to 0193–0203, not lost. The old snapshots remain main's byte-exact files. All other original draft paths survive byte-exact; the five hand merges require human judgment and have been checked. Original certification checkpoint and browser artifacts remain historical, using their original migration numbers; this report is the authoritative mapping. Numbered working SQL copies are also supplied with reconciled numbers. No applicable Modules 10–11 rollback scripts existed to renumber; other developers' rollback scripts remain untouched. Any rollback requires a separately reviewed additive reversal, never replaying old security policies.

## Historical and legacy safety

Before/after hashes match for all five existing AML assessments, pinned policy snapshots, calculation runs, approval decisions and publications. The current approved assessment and the superseded historical assessment retain their exact records, scores and pinned versions. No historical fact was backfilled or status directly altered.

Existing incomplete assessment `SUP-AML_CFT-2026-00004` remains submitted. Its sources block approval; it must be returned through the existing correction command, completed, recalculated and resubmitted for independent review. The rolled-back SQL regression proves this blocker applies at BOTH stages and does not apply to approved/superseded history.

## Checks

- Drizzle integrity check: PASS, no warnings.
- Main/draft SQL preservation, journal indices/tags, timestamps, snapshots/dependencies: PASS.
- Targeted automated regression: **120 tests in 8 files PASS**.
- Existing rule verification: PASS 1, 4, 5; cases 2/3 skipped because no completed unevaluated consequence exists. Not reported as exercised.
- Merge-readiness SQL: PASS legacy correction, sealed-history exclusion, shared post-licence projection and positive/uncleared/negative determination rules; transaction rolled back.
- Production build: PASS; existing large-chunk warnings only.
- Platform type checks: build OK after changes. No independent redundant compiler run.
- Browser smoke: Prudential assessments page; approved AML assessment and HIGH rating; own closed supervisory action, response/evidence count and accepted review; unpublished/cancelled/internal/other-institution identifiers and confidential note absent; shared post-licence licence/service selection. No new application or assessment created. Also on screen: the accepted return still shows Equity to Assets 12.5 % (calculated); the older incomplete assessment SUP-AML_CFT-2026-00004 lists "Fact sources require correction", approval shows as blocked and "Return for correction" as available to the supervisor.

## Risks and acceptance

The larger methodology's inherited configuration defects (DEF-M11-09) stay deferred, not a merge blocker for the smaller certified methodology. A permitted manual-source case and another institution's existing fact-evidence record were not newly exercised. The post-licence smoke does not repeat the other developer's full approval workflow; its restored server rules were checked by targeted SQL. Pre-login currency requests return 401, but signed-in journeys complete without page errors. The return Metrics tab logs a duplicate-row-key warning when a return has two versions (display only, figures correct; not changed here). Existing warning-only accessibility messages in tests and bundle-size warnings were not expanded into unrelated work.

Accepting applies the recorded structure changes automatically; this draft's own data never moves to your app. Acceptance readiness is pending successful database replay after the timestamp repair. Earlier browser and data-level checks above are historical evidence, not checks of the rebuilt draft database. No automatic acceptance is requested or performed.
