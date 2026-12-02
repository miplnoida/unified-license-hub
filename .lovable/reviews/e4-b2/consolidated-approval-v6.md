# Consolidated approval request v6 - 2 Dec 2026 12:45 UTC

Items 1-6 of v5 are applied (record: `results/execution-2026-12-02-round3.md`). Open requests:

| # | Item | Statement / rollback | Tested | Depends on | Holds until decided |
|---|---|---|---|---|---|
| A | DEF-E4-26 one Primary User per institution in the membership store | `sql/v8/def-e4-26-single-primary-membership.sql` / `.rollback.sql` | cancelled run, 10 checks | none | lifting the Primary User hold; membership request + approval can still create a second Primary |
| B | Lift the Primary User hold | `sql/v7/s16-containment-primary-user-replacement.rollback.sql` plus the companion change to the request-approval routine (to be written with A) | not yet | A, certificate download check | Primary User change request 06f441fd, T02-03 cases, granting "Assign Primary User" |
| C | S7 profile visibility | NOT READY (`s7-final.md`) | no | - | - |

Owner actions requested:
- QA access: a workspace admin or owner session for this conversation, or password resets, so the 268-case queue can run.
- Conduct Analyst and Conduct Supervisor assignments and regulator, as listed in the round-3 record.
- Regulator assignments for the QA staff accounts (complaint attachments by staff now require regulator scope).
- Apex Commercial Bank has two approved Primary memberships (one without an account profile): decide which stays.
