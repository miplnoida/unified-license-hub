# Consolidated approval request v5 - 2 Dec 2026 (nothing below is applied)

Each item can be approved on its own. Exact statements and rollbacks are the named files under
`.lovable/reviews/e4-b2/sql/`. Evidence: `results/execution-2026-12-02-round2.md`.

| # | Item | Statement / rollback | Tested | Depends on | Holds until applied |
|---|---|---|---|---|---|
| 1 | Primary User containment (replacement suspended on both routes, Super Administrators included; first-time assignment and other requests unaffected) | `v7/s16-containment-primary-user-replacement.sql` / `.rollback.sql` | cancelled test, 14 checks + no-side-effect + rollback | none | the pending Primary User change request and any replacement stay blocked by instruction only |
| 2 | S16 institution access integrity (26 routines, 8 read rules, two shared rules) | `v5/s16-institution-access-integrity.sql` / `.rollback.sql` | 26/26 routines, 8/8 rules, officer and Super Administrator unchanged | none | ended/expired/future access refusals in T02-04-B and the institution-user negatives of modules 07 and 09 |
| 3 | S16b licence-certificate file rule | `v5/s16b-certificate-storage.sql` / `.rollback.sql` | compiles; expression measured; no real download | item 2 | certificate access by an expired link |
| 4 | DEF-E4-24 complaint attachments | `v7/def-e4-24-complaint-attachments.after-s16.sql` (with item 2) or `.standalone.sql` (without) + rollbacks | authorization table in section 3 | variant choice | complaint attachment cases: the routine fails today for every signed-in caller |
| 5 | DEF-E3-46b correspondence direction | `v7/def-e3-46b-correspondence-direction.sql` / `.rollback.sql` | screen rule tested (4); routine not run | none | DEF-E3-46b retest |
| 6 | Navigation icon (one menu row) | `v7/nav-icon-portfolio-intelligence.sql` / `.rollback.sql` | check reproduced failing; fix not run | none | CI navigation-icon check |
| 7 | S7 profile visibility | NOT READY - see `s7-final.md`: final statements, screen changes, authorization tests and rollback are not written | no | - | no case held; visibility cases are not PASS while behaviour breaks their criteria |

After item 2 is applied and verified, lifting item 1 is its rollback file, and the Primary User change request,
the T02-03 cases and granting "Assign Primary User" need a separate explicit authorization.

Owner decisions requested (no change prepared):
- DEF-E4-26: should creating a new "primary" portal account for an institution that already has a Primary User be refused?
- DEF-E4-24: should the unscoped legacy "admin" acceptance in the complaint-attachment routine be narrowed?
- Conduct Analyst: assign "Conduct Analyst" and a regulator to `qa-e4-analyst@qa.olras.invalid`, and name the second conduct identity for approval steps.
- QA access: password resets and regulator assignments for the four QA staff accounts, or a workspace admin/owner session.
