# Batch E1 — approval request (NOT EXECUTED)

The preview and the test server share one database. Every item takes effect on both at the moment it runs.

## Group 1 — new blockers found during E1 retests

### B2. Two of the B functions fail on the next error (High)
After B, the temp-table error is gone. A read-only call as the QA super admin returned:
- `correspondence_thread_feed`: 400 `column l.entity_name does not exist`. `licensees` has `name`, not `entity_name`.
- `entity360_timeline`: 400 `DELETE requires a WHERE clause`. The database's safe-update guard blocks `DELETE FROM _e360_tl;` on the function's own temp table.
- `fp_regulator_positions`: 200 `[]`. Works.

Exact change (full definitions, everything else byte-identical to live):
- `sql-b2-correspondence_thread_feed.sql`: `l.entity_name` → `l.name` (2 places, lines 69 and 96).
- `sql-b2-entity360_timeline.sql`: `DELETE FROM _e360_tl;` → `DELETE FROM _e360_tl WHERE true;`.

Security: none. Owner, SECURITY DEFINER, search_path, grants and access checks are unchanged. Rollback: the `.rollback.sql` files (live definitions as of now). Acceptance: both calls return 200, and Communications threads and the Entity 360 timeline show data.

### N1. Role-change emails reach real Super Admins (High, occurred)
Creating four QA staff accounts queued 8 `user.role_changed` events, delivered as 16 in-app notices and 12 emails to rohit@, super_admin@ and system_administrator@mishainfotech.com. The trigger fires on every `user_roles` insert or delete; the create function deletes and reinserts roles. The event config sends `in_app` and `email` to role `super_admin`. C does not cover this, because it is a different event.

Options (choose one):
- N1a: switch `user.role_changed` to in-app only, using the Notification Engine screen. This changes a live notification rule. Rollback: re-enable email.
- N1b: keep the setting, and accept emails for each further QA account or role change (about 3 emails per role change).

### N2. Uncontrolled notifications in write journeys (High, preventive)
Many workflow and assignment events notify by role, for example the next step's role or supervisors. A QA application moving through a live workflow would email real officers who hold that role. To test write journeys safely, one of these is needed:
- N2a: run write journeys only on QA workflows whose steps route to the QA-E1 roles' users. This needs dedicated QA roles, so role-based recipients are QA users only. No database change; done through the normal UI. **Recommended.**
- N2b: pause the email channel for the events used, during the test window. This changes live rules.

## Group 2 — prepared earlier, presented together for immediate approval
| Item | Document | Change |
|---|---|---|
| Correction save (G01) | `application-correction-sql-approval.md` | Lets authorized applicants save applications returned for correction |
| Returns writes + appeal event logging (G08/G09/G10) | `returns-write-grants-approval.md` | Six INSERT/UPDATE/DELETE grants; RLS unchanged |
| Report registers (G12) | `report-register-read-approval.md` | Three authenticated SELECT grants (`entity_appointments`, `ownership_interests`, `parties`) |

## Group 3 — separate security decisions
- Public register (signed-out): `GRANT EXECUTE ON FUNCTION public.public_entity_register_search(jsonb) TO anon;`. The function is SECURITY DEFINER and lists licensees that are not merged, with their licence numbers, types and validity. Security: anyone on the internet can search institutions and licences. This is the intended purpose of a public register, but confirm that every returned field is publishable. Rollback: `REVOKE EXECUTE ... FROM anon;`. Acceptance: a signed-out search on /registry/entities returns Rodney Bay.
- Application visibility (G19): Rodney Bay's Primary User sees 0 pre-licensing applications, because `APP-2026-002011` is linked only by its institution field. The fix needs the list function to include applications whose institution matches an approved membership. Security: it widens visibility to every approved member of that institution, which also means secondary users. Exact SQL will be drafted only if you release this hold.

## Group 4 — conditional items
- D1 fee rules: only one rule exists (`QA-B1 Rule`, inactive), so implementing rule consumption changes no existing charge. Live semantics: `rule_type` is calculation, discount or exemption; `condition` is {field, operator, value} on form data; `priority` is ascending; there is no currency (it comes from the fee configuration) and no effective date. Proposed change: in `fee_assessment_resolve_lines`, after the base amount, apply active rules for that configuration in priority order: exemption → 0; discount → minus percent, then minus amount, with a floor of 0. Calculation rules need a safe server-side expression evaluator, so they are excluded unless you want them included. Exact SQL will follow approval of these semantics.
- D3 duplicate rules: the generator scores from `complaint_duplicate_scoring_config` only. Proposed narrow fix: the generator skips a component when its mapped rule is disabled (exact_email → email weight, same_institution_product → licensee weight, keyword_overlap → description similarity). Weights stay as configured. Rules with no scoring component (fuzzy_name, exact_phone, same_intermediary, same_issue, time_window) get labelled "not scored" in the panel. Rollback: the previous function body.
- D2: on hold.
