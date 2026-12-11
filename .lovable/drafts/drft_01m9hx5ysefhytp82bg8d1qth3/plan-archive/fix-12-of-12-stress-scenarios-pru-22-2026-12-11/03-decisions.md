# Decisions from the owner

1. **Who may draft and run.** Drafting, editing, submitting and retiring a scenario need `prudential_supervision.manage_config`, like approving. Running an approved scenario needs `prudential_supervision.edit` and the institution must be within the officer's scope (`can_read_prudential_entity`). The Run button is a `GuardedButton` on `prudential_supervision.edit`; all scenario page buttons are on `prudential_supervision.manage_config`.
   - `prudential_stress_scenario_run` therefore calls `enforce_permission('prudential_supervision','edit')` then the institution scope check; a manage_config holder without edit cannot run.
   - Section 0 of `verify-fix12.sql` lists who holds manage_config and who holds edit, and whether fewer than two people hold manage_config (no one could then approve).

2. **Threshold date.** Ratios are judged against the thresholds in force on the day of the run, taken as today in the regulator time zone (`returns_local_today()`), not at the return's period end.
   - Each run shows the unshocked baseline judged against the same thresholds as the shocked figures, so only the shock differs between the two columns.
   - The run stores, per threshold used, the threshold id, the version id and number, and the comparator and values, so it can be reproduced.
   - The run also resolves each threshold at the return's period end. If any differs (other threshold, other version, or other values), the results carry the note: "Thresholds changed since this return's period; judged against current thresholds." The period-end resolution is stored for reference and is never used to judge.
   - Consequence: the baseline outcome of a run can differ from what detection flagged for that return, which judges at period end. The note is what explains this on screen. The formulas stay those effective at the return's period end, the same ones the return itself was calculated with; only the thresholds move to today.
   - Verification: a Section 1 check publishes a different threshold version inside the rolled-back transaction and confirms the run judges against today's, stores both, and carries the note; a run with unchanged thresholds carries no note.

3. **Which return.** The officer picks the return type. The run uses the institution's latest accepted filing of that type: latest period end first, then latest acceptance, and within the filing its latest ACCEPTED version.
   - `prudential_stress_scenario_run(_entity_id, _scenario_id, _return_definition_id)`. When the institution has accepted filings of exactly one return type, the parameter may be empty and nothing is asked on screen. With several types and none given, the server refuses with `RETURN_TYPE_REQUIRED`; a type with no accepted filing is refused with `NO_ACCEPTED_RETURN`.
   - New read `prudential_stress_run_return_options(_entity_id, _scenario_id)` (see approved changes) lists the return types that have an accepted filing, each with its latest period end, for the picker on the Scenario runs card.
   - Figures from the institution's other return types are not used. A shock on a measurement the chosen return does not report shows as "Not applied: not reported".
   - The run stores the return type, filing and version used.
