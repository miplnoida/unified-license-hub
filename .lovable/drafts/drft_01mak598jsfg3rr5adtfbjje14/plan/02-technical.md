# Technical details

**Database: one migration, one function replaced**
- `staff_sector_regulator_internal`: when the sector has no regulator, the `person` source applies only if the single resolved regulator equals `profiles.regulator_id`. A regulator known only through another portfolio no longer counts. The `existing_responsibility` and `sector` sources stay as they are.
- The refusal message points to editing the person's responsibility under the right regulator.
- Same signature and grants. No table, row or policy changes. `staff_portfolio_replace` already takes its regulator from the stored portfolio and enforces `staff_responsibility_actor_require`, so it is unchanged.
- The rollback restores the current function body.

**Screen: two files**
- `regulatorResolution.ts`: optional fixed regulator, used only for sectors without a regulator and only for the licensing function. Sectors that have an owner still resolve to that owner, so mixed owners are still refused.
- `ResponsibilityDialog.tsx`: pass the edited portfolio's regulator in edit mode. Add mode is unchanged.
- This screen limit is not the security boundary: the server already lets an authorised administrator edit any area for a regulator they manage. That behaviour is not widened.

**Example data**
- `db/snapshots/15-restricted-licensing-roles.sql`: Real Estate gets `regulator_id` null and its real name, matching the app. The draft row is corrected to match.
- Add one Apex-owned and one Saint Lucia-owned Real Estate example application and licence.

**Tests**
- New rollback-only `supabase/tests/regulatory/real_estate_explicit_regulator.sql` for the table of checks.
- A small screen test for the fixed-regulator rule in edit mode.
- Re-run `staff_open_work_safeguard`, `staff_sector_responsibilities`, `record_boundaries`, `application_regulator_boundary`, `licence_responsibility`, `function_specific_authority`, `restricted_licensing_stage_authority`, `operations_role_six_workflows`, `education_and_ai_investment_workflows` and `final_approval_combined`.
- Browser run of the administrator steps, then the two officers and one refused officer.
- Confirm that the main migration journal is still an unchanged prefix, then read the newest build and typecheck entry.

**Records**
- Update `roadmap.md`, the staff impact figures and the one-line rule in `drizzle/AGENTS.md`.
