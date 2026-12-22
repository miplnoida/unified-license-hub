# Merge readiness for Modules 10-11 (this draft only)

Functional scope is closed at 45/45. This run only makes the draft safe to accept. No new functionality, no rerun of the 45 cases, nothing accepted, merged, published or deployed, and the app's own data is not touched.

Time box: 20-30 minutes. A step that makes no progress in 5 minutes is recorded as a risk and the run moves on.

## What was checked just now

- The app's newest structure change is still **0192**. The app added 0180-0192 (thirteen post-licence and fit-and-proper changes) after this draft branched at 0179.
- This draft holds eleven changes of its own numbered 0180-0190, so the numbers clash and must move to **0193-0203**.
- Every one of the draft's eleven changes is already dated later than the app's 0192, and they are in order. The dates therefore stay as they are, which keeps this draft's own data intact (no change is run twice).
- No database routine or access rule is defined by both sides: the app's thirteen changes and the draft's eleven touch different routines and rules.
- Files changed on both sides: the functional tracker, the roadmap, the database working rules, the generated data types file, and the numbering records. No screen or logic file was changed by both.
- Existing assessments in this draft: one approved and published (complete source details), one superseded (formerly approved, source details incomplete), one submitted before the source rule (incomplete), two drafts without facts.

## Mapping

```text
0180 return_form_field_linked_to_measure                      -> 0193
0181 assessment_policy_basis_matches_methodology              -> 0194
0182 calculation_setup_carried_to_new_methodology_version     -> 0195
0183 methodology_activation_requires_independent_approval     -> 0196
0184 institution_action_access_scoped_only                    -> 0197
0185 institution_response_only_on_listed_actions              -> 0198
0186 methodology_new_version_carries_facts                    -> 0199
0187 scoring_copy_carries_fact_bands                          -> 0200
0188 excluded_factor_questions_not_applicable                 -> 0201
0189 aml_fact_provenance_required                             -> 0202
0190 aml_submit_always_opens_review_round                     -> 0203
```

If the app has moved past 0192 by the time the update lands, the same order is kept and the block starts at the next free number.
