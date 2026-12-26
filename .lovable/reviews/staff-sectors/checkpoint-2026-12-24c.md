# Checkpoint 24 Dec 2026, third (draft only) - Recommendation: HOLD

## Finished (changes 0341-0344)
- 0341 Institutions and licences follow the person's authorised regulators. "View all institutions" opens the institution and licence record only; case files, fees, documents, changes and actions need the regulator. AML/CFT readers keep today's record access.
- 0342 Existing High defect closed: institution users could list every institution's licences, terms and certificates, and could write information requests and advisory assessments directly. Now own records only.
- 0343 Finance receives application number, licence type and applicant name only for payments it may verify. Staff without an application right could open approved applications through the portal rule; closed.
- 0344 Queue: workflow record rule compared the wrong column. 2,000 temporary applications (removed): about 4 s earlier -> under 0.3 s. 198 account/filter/order/page combinations identical.
- Missing-regulator notice viewed on screen; four ordinary officers refused by queue, list, search and direct link.
- T01-04-A/B/C rerun on a prudential policy (cases/T01-04.txt). Original result sheet is not in the version 25 workbook; the saved note names it. This policy type has no simulation screen, so the "simulate" part of T01-04-A is not shown.
- Tests: institution_regulator_scope, application_regulator_boundary, staff_open_work_safeguard, staff_sector_responsibilities pass.

## Open High defect, NOT fixed (found in T12-01-B)
- Another regulator's supervisor (m1415-outofscope) approved SP-2026-00001 directly. supervisory_plan_lifecycle checks the permission and self-approval, not the plan's scope.
- The same person can also read the plan: the market_conduct branch of supervisory_plan_read accepts any regulator (supervisory_intervention / supervisory_attention use the same branch).
- Also without a scope check: supervisory_plan_item_save, supervisory_intervention_decide, supervisory_intervention_link_activity.
- Fix idea: non-AML plans need an assignment to one of the plan's institutions, or the plan's regulator among the person's regulators; AML_CFT unchanged. Then rebuild a clean plan: SP-2026-00001 is defect evidence and must not be counted.

## Not completed
- Scenarios 10, 11, 12, 19, 20, 25, 26, 28; formal closing of the other 20.
- Regression: evidence filing for the 19; fee-setting part of T08-01-B; the other 44 (T12-01 started and failed; p12.py has the T12-04 steps ready).
- Supplementary W-01, R-03, D-08, C-01, C-03, E-04. Background checks 3 of 3 stand; not repeated after 0341-0343.
- Licensing journeys: not retested after the Finance and access changes.
- Independent review, full test suite, migration replay, rollback rehearsal, staff impact assessment, workbook, final report.

## Continue
Copy scripts to /tmp/ss. Planning prerequisites: db/snapshots/10. Earlier definitions for rollback: 17-, 18-, 19-before.sql.
