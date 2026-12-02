# Multi-regulator scenarios and package compile - 2 Dec 2026 (EXECUTED, nothing kept)

Method: `tools/build_harness.py` + `tests/multi-regulator.plpgsql`. The statements below were created
inside one statement that is cancelled at the end; afterwards a read confirmed none of the new routines,
rules, triggers, the synthetic regulator, the synthetic portfolios or the settings change exists and the
QA accounts are unchanged. Synthetic QA records only: QA-E3 Registration Applicant Ltd, regulator A =
QA-B1 Regulator (through its sector), regulator B = a synthetic second regulator added through a
supervision assignment inside the test, target = the blocked QA applicant linked to that institution
inside the test.

## Compiled in this run (23 statements, all compiled)

| Package | Statements compiled now | Note |
|---|---|---|
| S2 role authority (v3) | 9 of 68 | every statement changed since the last full compile (all-regulators rule, `assign_role` key) plus the routines the scenarios need; the other 59 are unchanged text from the full compile of 2 Dec (`s2-compile-and-tests.md`) and were NOT re-run |
| S6 access-request authority (v3) | 1 of 17 (+ the 4 scope routines, identical to S2) | the authority rule; the review/decide commands are unchanged text from the earlier compile and were NOT re-run |
| S7 (v3) | 4 of 4 | first compile |
| S13 (v3) | 1 of 1 | first compile |
| S11 | 1 of 1 | first compile; receipt issue itself not exercised (no payment journey) |
| S15 | 2 of 2 | first compile; screen not re-tested |
| S10 | 1 of 1 | ran inside the test, then cancelled; setting unchanged (`in_app,email`) |
| DEF-E4-15 profile-change log | 4 of 4 | first compile + behaviour test A1 |

S12 was not re-run: its text is unchanged since the 11-case compile of 2 Dec (`s12-compile-and-tests.md`).

## Multi-regulator scenarios (owner list)

Actors: QA administrator (holds edit-accounts and assign-role), QA officer (holds the licence workflow
action used by S6 review), QA approver (built-in administrator level, used by S13), QA analyst (no
operation permission). Institution regulators resolved = 2.

| # | Officer's regulator assignments | Covers institution | Edit account (S2) | Assign roles (S2, `assign_role`) | Review access request (S6) | Assign Primary User (S13) | See account in list (S7) | Actor without the permission |
|---|---|---|---|---|---|---|---|---|
| M1 | only A | no | REFUSED | REFUSED | REFUSED outside regulator scope | REFUSED ENTITY_OUT_OF_SCOPE | no | REFUSED |
| M2 | only B | no | REFUSED | REFUSED | REFUSED outside regulator scope | REFUSED ENTITY_OUT_OF_SCOPE | no | REFUSED |
| M3 | A and B | yes | allowed | allowed | allowed | allowed | yes | REFUSED (S2 false; S6 "no permission") |
| M4a | A + expired B | no | REFUSED | REFUSED | REFUSED | REFUSED | no | REFUSED |
| M4b | A + future-dated B | no | REFUSED | REFUSED | REFUSED | REFUSED | no | REFUSED |
| M4c | A and B + an expired third regulator | yes | allowed | allowed | allowed | allowed | yes | REFUSED |
| M6 | Super Administrator, no assignment | yes | allowed | allowed | allowed | - | - | - |
| M7 | no assignment at all | no | REFUSED | - | - | - | - | - |

S13 "allowed" was undone inside the test before the next scenario. S6 "allowed" means the authority
rule passed; workflow controls (requester/reviewer/decider separation) were proven in the earlier S6 run.

## Role assignment key and protections

| # | Check | Result |
|---|---|---|
| K1 | Holder of `assign_role` may grant an ordinary role | yes |
| K2 | Holder of `assign_role` may grant a protected role | REFUSED |
| K3 | Staff without `assign_role` may grant an ordinary role | REFUSED |
| K4 | Holder assigns roles on own account | REFUSED |
| K5 | Super Administrator may grant a protected role | yes |
| K6 | Holder acts on a Super Administrator account | REFUSED |

## DEF-E4-15 profile-change log

A1: QA administrator changes own phone twice with the same value -> exactly 1 entry, changed field
`phone`, marked self-service, actor = the QA administrator. Cancelled with the test: live log has 0
`profile_updated` entries and the phone is unchanged.

## Not executed

- A full re-run of the 59 unchanged S2 statements and 12 unchanged S6 statements.
- The scenarios through the browser: they need S2/S6/S7/S13 applied, a real two-regulator QA institution
  and QA officers with regulator assignments (none exists; QA-B2 pending).
- Two-session concurrency for the last-Super-Administrator lock.
