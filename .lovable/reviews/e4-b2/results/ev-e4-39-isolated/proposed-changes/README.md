# Proposed database and security changes (not applied)

Prepared once during EV-E4-39 (isolated QA draft). None of these was run in this draft or anywhere else. Each has its rollback beside it.

| # | Defect | What it changes | Kind | File |
|---|---|---|---|---|
| P1 | D-ISO-02 Save Roles fails | One comparison in the role-saving routine (`ur.role::text = p.role`) | Database | `P1-save-roles.sql` |
| P2 | D-ISO-03 "Verify payments" cannot be ticked | Adds the action to the role screen's catalogue; grants it to nobody | Database (data) | `P2-verify-payments-on-role-screen.sql` |
| P3 | D-ISO-09 / DEF-E3-82 Finance sees no payments | Read-only rule: Verify payments + coverage of the application's regulator | Security | `P3-finance-reads-payments.sql` |
| P4 | D-ISO-08 No screen for fee / fit-and-proper declaration | Table privileges so an admin screen can exist; row rules already in place | Security + screen | `P4-licensing-prerequisite-settings.sql` |
| P5 | D-ISO-19 Configuration save accepts another regulator's record | `config_save` refuses a regulator-owned record outside the caller's regulator scope | Security | `P5-config-save-regulator-scope.sql` |
| P6 | D-ISO-15 Post-licence request refused for the institution's Primary User | Creation checks resolve the institution of a licence through the links recorded at issue; no licence row changes | Database | `P6-post-licence-institution-of-licence.sql` |

D-ISO-01 (no on-screen regulator chooser): owner decision received 9 Dec 2026 - chooser made visible on configuration screens in the draft (screen change, see `working-regulator-and-post-licence.md`). P5 is the server half of that decision.

P5 and P6 were prepared after the first four and are equally pending. Neither could be trial-run: this draft's direct connection may not change routines.

Cases waiting on these: T04-04-C (P3, P4), T08-02-A (P3), T02-05-C and the staff-role cases (P1, P2), post-licence cases T05-* and the post-licence review declaration (P6), regulator-scope refusal on configuration saves (P5).
