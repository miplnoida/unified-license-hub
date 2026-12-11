# Changes made on approval

1. **Return type options follow the scenario.** `prudential_stress_run_return_options(_entity_id, _scenario_id)` lists only return types that have an accepted filing of the institution and whose latest accepted version reports at least one measurement the chosen scenario shocks. The picker on the Scenario runs card reloads when the scenario changes; with no option left it shows "No accepted return of this institution reports a measurement this scenario shocks" and Run is disabled. The run routine applies the same test and refuses `NO_SHOCKED_MEASUREMENT_REPORTED` for a type outside the list.

2. **Regulator match.** A run is refused with `REGULATOR_MISMATCH` when the scenario's regulator is not the institution's regulator, checked before the sector check. The institution's regulator is taken from the same source the scoped permission check uses for that institution (confirmed against `has_scoped_permission` before building, not from the header's working regulator). Where an institution has more than one regulator, the scenario's regulator must be one of them; the review note states exactly which columns were used.

3. **Run scope.** `prudential_stress_scenario_run` checks `has_scoped_permission` for `prudential_supervision.edit` on that institution, the scoped check Fix 7 uses, in addition to `can_read_prudential_entity`; Super Administrator as that check already allows. Section 1 adds: an officer holding edit but not scoped to the institution is refused; a manage_config holder without edit is refused. The Run button stays a `GuardedButton` on `prudential_supervision.edit`; the server remains the boundary for scope.

4. **Subscription package gate.** `/prudential/stress-scenarios` and its navigation entry use module `prudential_supervision`, which `src/lib/subscriptionPackages.ts` already maps to the existing `prudential` feature (Package B). The route is wrapped like `/prudential/stress-indicators`, and a unit test asserts the new route's module resolves to the `prudential` feature and is hidden when that feature is off. No new feature or module is added.

5. **Order of work after this fix.**
   1. Build Fix 12 as planned.
   2. Build Fix 9 with the four changes approved on 2026-12-11 (legacy versions resolve as today; no-version thresholds publishable once; Archive prepared then confirmed; deterministic choice between overlapping versions), taking the next free migration numbers after Fix 12.
   3. Re-run `verify-fix10.sql` and `verify-fix12.sql` against Fix 9's threshold resolution and report every line that differs from the saved outputs, or that none does.

   Open point carried from the Fix 9 handover, to be settled when Fix 9 starts and not decided here: the drafted Fix 9 migration departs from the approved plan in two places (unpublished changes kept in a separate staff-only list instead of on the threshold, which drops the "publish first" refusal; a frozen copy of the threshold for older versions). Fix 9 will be built to the approved plan with the four changes unless the owner accepts those two departures.

   Still open from earlier fixes and not part of this plan: Fix 11's second-officer Approve journey, the missing submitter name and its paperwork; the Fix 4 review note.
