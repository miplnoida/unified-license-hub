# Checkpoint 24 Dec 2026, sixth (draft only) - Recommendation: HOLD (stopped at the owner's request)

See results.md.

## Changed this round (0371-0378; earlier definitions: 47-, 48-, 51-, 52-, 53-before.sql)
- 0371, 0373, 0374 notices and files follow the record; unknown or missing records refused. 0372 renewal needs a second officer.
- 0375 register entries follow their record; 0376 no direct changes to register entries; 0377-0378 activity log follows its record.
- Services: notice sender, conduct digest (one per regulator, NOT exercised), audit export (reason and source checked on the server).
- Dashboard deadline tiles open the list that narrows.

## NOT done
- Proof that the renewal-application exception cannot be misused: only the browser, override and forged-marker attempts on the licence page were run. The application route needs the app's 0325 first.
- supabase/tests/regulatory/02_phase_2_entity_supervision.sql still fails: move p2_act_as to pg_temp, set coverage_mode='listed' on the scoped portfolios, clear the actor before the later fixtures. Expected assertions stay.
- Database regression tests for 0368-0378.
- Combining the app's 0324-0330: THREE overlaps - license_lifecycle_action, license_adverse_matter_case, perform_final_workflow_approval.
- Full test suite, upgrade and rollback rehearsal, AML/CFT comparison, independent review, staff impact script, workbook, final report.
- db/snapshots does not include this round's practice records.

## Notes
- AML record types keep the old open rule in staff_record_in_scope (freeze) - owner to know.
- staff_sector_responsibilities_change answers three invalid entries with "Reload and try again" (nothing is saved).
- LIC-2026-000004 has a renewal open, started by the Super Administrator. Draft Licensing Officer Two has only ended responsibilities.
- Supervisors told of a late letter hold no right to open the letters page (Low). Certificates cannot be produced here: the signature picture is missing in this draft.

## Restart
S25 and S26 on screen, S10 planned entry, the supervision test, tests for 0368-0378, then the app's changes.
