## Technical details

- **Base and overlap:** app `0324`–`0330` against draft `0324`–`0378`. Draft entries are renumbered after the app's, byte-exact app files, using the draft history repair procedure.
- **Overlapping functions:** `perform_final_workflow_approval` (app `0325`, draft `0327`), `license_adverse_matter_case` (app `0327`, draft `0341`), `license_lifecycle_action` (app `0327` revokes execute, draft `0341` replaces the body). One follow-up migration carries the merged bodies.
- **Privileges:** `license_lifecycle_action` has no `authenticated` execute; `license_actions` has no client insert, update or delete.
- **File conflicts:** `drizzle/AGENTS.md`, `roadmap.md`, `LicenseCurrentStepPanel.tsx`, `ApplicationQueue.tsx`, journal and snapshots, generated types. `applicationGovernedOps.ts` changed on both sides without a conflict and is checked by hand.
- **Renewal exception:** `license_renewal_decider_independent` and `trg_license_renewal_second_officer`, exercised through `apply_post_license_effect`.
- **Supervision test:** `p2_act_as` moves to `pg_temp`, scoped portfolios get `coverage_mode='listed'`, and the actor is cleared before later fixtures.
- **New tests** go under `supabase/tests/`, each in a rolled-back transaction.
- **AML/CFT:** the `supervisory%` branch of `case_regulator_boundary` on `audit_logs` is split, so AML-domain records regain the app's visibility and other supervisory records keep the view right. No AML function, configuration or record changes.
- **Rehearsal:** the rollback, the re-apply and the fingerprints run in one migration call that ends by raising its report, so the database and history return to where they were. Row counts, content fingerprints and the applied-migration list are compared before and after the call.
- **E-04:** `pg_cron` and `pg_net` are installed here; whether the 15-minute `sla-escalation-sweep` schedule is active is the first thing checked.
