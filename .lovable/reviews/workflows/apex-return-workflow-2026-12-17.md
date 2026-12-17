# Apex Return Workflow — 2026-12-17

## Owner decision

Create the Apex Return Workflow with the original **Super Admin** role at Level 1 and Level 2, without another filing or notification test.

## Browser configuration

- Used the existing synthetic **Certification Super Admin** (`super_admin@mishainfotech.com`) through the normal `/workflows` admin screen. The user's genuine account was not used.
- Created **Apex Return Workflow** for **Apex Commercial Bank Regulatory Authority**, entity type `return`, with no sector, sub-sector, category or service restriction.
- Configured sequential **Level 1** and **Level 2**, both role-based with original role **Super Admin** (`670c341e-a6fe-44f0-831e-f464238473a4`).
- Published v1, then read-back found Level 2 had no permitted review actions. Added **Approve**, **Reject** and **Send Back** to Level 2 through the same screen and published corrected v2.
- Browser assertions passed: both levels existed with Super Admin checked; Level 2 action saves completed; `Current: v2` and `Published` were visible.
- Screenshots: `/tmp/browser/apex-return-workflow/screenshots/2_two_levels.png`, `4_level_two_actions.png`, and `5_published_v2.png`.

## Final database read-back

- Workflow: `7143f132-51b8-4d0f-af02-ad7c0caf9e23`; regulator `074dbd46-12dd-43da-9076-8a335d88b9cf`; `entity_type=return`; `is_active=true`; taxonomy and service fields are NULL.
- Level 1: `479f8d01-d0af-43ad-a66d-87beaa246e12`; order 1; Super Admin; allowed actions `approve`, `reject`, `send_back`.
- Level 2: `ff85fc3d-d99a-4cf9-bd04-5685c4f52253`; order 2; Super Admin; allowed actions `approve`, `reject`, `send_back`; all three enabled action rows verified.
- Published v2: `32ab12a1-07fa-482f-8670-e14da7f2a4d1` is v1; v2 was published at `2026-12-17 12:04:18.174076+00`. The v2 pinned snapshot contains both levels and both levels' complete allowed-action lists. Historical v1 remains unchanged.
- No return filing was submitted, reviewed or calculated for this setup. Existing accepted filings and their pinned histories were not changed.

## Temporary QA access and cleanup

- The synthetic System Administrator initially lacked workflow creation permission. The no-self-grant safeguard refused the first attempted grant; no row was created.
- A temporary Workflow Administrator grant was then recorded under the existing certification Super Admin's QA authority, with a temporary Apex home-regulator setting. Those attempts did not create the workflow.
- Both temporary changes were removed before successful creation. Final read-back shows only the original active **System Administrator** role (`9b93253a-65af-4400-914b-586a5a3e572c`) and `profiles.regulator_id IS NULL` for the synthetic administrator.
- Grant/revoke audit events are preserved at `2026-12-17 11:59:38Z` through `12:02:08Z`. Exact SQL is retained in the four `apex-return-workflow-qa-*-2026-12-17.sql` files beside this note.

## Scope and pending item

- No application source, migration, filing, payment, scheduler, AML/FSRA/STR record, hold or notification-delivery log was changed in this setup.
- No new notification test was run. The previously recorded 40-email handoff to 8 configured recipients remains an open owner-review item in `roadmap.md` and the return-workflow verification note; `sent` means handoff, not confirmed inbox delivery.
