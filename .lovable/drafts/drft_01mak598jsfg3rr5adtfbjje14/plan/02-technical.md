# Technical details

**Database: one migration**
- `staff_sector_regulator_internal`: when the sector has no regulator, the `person` source applies only if the single resolved regulator equals `profiles.regulator_id`. A regulator known only through another portfolio no longer counts. The `existing_responsibility` and `sector` sources stay as they are.
- The refusal message points to editing the person's responsibility under the right regulator.
- Shared placement rule, enforced in the existing scope trigger `regulatory_validate_portfolio_scope` on insert and on a change of sector or portfolio. This covers `staff_portfolio_replace`, `staff_portfolio_scope_add`, `staff_responsibilities_batch_save` and `staff_sector_responsibilities_change`:
  - Sector without a regulator: allowed for the `license_management` function under an active regulator. Other areas keep today's rule (own recorded regulator or existing coverage of that sector).
  - Sector with an owner: the portfolio regulator must be the owner, or hold an active mandate for that function and sector.
  - `aml_supervision` portfolios are left exactly as they are (freeze).
- The same rule re-checks existing listed sectors when a portfolio's regulator or function changes (`regulatory_validate_portfolio`).
- Administrator authority stays with `regulatory_structure_assert_admin`, `staff_responsibility_actor_require` and `sec_staff_portfolio_guard`. The tables have no client write policy, so the routines are the only write path.
- Existing rows are not re-validated, changed or removed. Signatures and grants stay the same.
- Before finalising, read live entries for any that would break the new rule, and report them.
- The rollback restores the current function bodies.

**Screen: two files**
- `regulatorResolution.ts`: optional fixed regulator, used only for sectors without a regulator and only for the licensing function. Sectors that have an owner still resolve to that owner, so mixed owners are still refused.
- `ResponsibilityDialog.tsx`: pass the edited portfolio's regulator in edit mode. Add mode is unchanged.
- The screen only explains the choice; the server rule above is the boundary.

**Example data**
- `db/snapshots/15-restricted-licensing-roles.sql`: Real Estate gets `regulator_id` null and its real name, matching the app. The draft row is corrected to match.
- Add one Apex-owned and one Saint Lucia-owned Real Estate example application and licence.

**Tests**
- New rollback-only `supabase/tests/regulatory/real_estate_explicit_regulator.sql` for the table of checks, including direct calls to all four save routines as each refused actor.
- A small screen test for the fixed-regulator rule in edit mode.
- Re-run `staff_open_work_safeguard`, `staff_sector_responsibilities`, `record_boundaries`, `application_regulator_boundary`, `licence_responsibility`, `function_specific_authority`, `restricted_licensing_stage_authority`, `operations_role_six_workflows`, `education_and_ai_investment_workflows` and `final_approval_combined`.
- Browser run of the administrator steps, then the two officers and one refused officer.
- Confirm that the main migration journal is still an unchanged prefix, then read the newest build and typecheck entry.

**Records**
- Add this work to `roadmap.md` first. At the end, update it, the staff impact figures and the one-line rule in `drizzle/AGENTS.md`.
