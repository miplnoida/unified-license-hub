# S16 - institution access integrity: review and test record (NOT APPLIED)

Date: 2 Dec 2026, 09:45-09:55 UTC. Statement: `sql/v5/s16-institution-access-integrity.sql`; rollback (live text captured before any change): `sql/v5/s16-institution-access-integrity.rollback.sql`.

## Stores reviewed

| Store | What grants access | Gaps found (live) |
|---|---|---|
| Institution links (`entity_user_access`) | active link | 7 routines + 2 read rules ignore whether the link is active; 5 routines + 2 read rules ignore start / end dates |
| Institution memberships (`entity_user_memberships`) | approved membership | 1 routine ignores status entirely (returns filing); 14 routines + 4 read rules accept an approved membership whose start date is in the future or whose end date has passed |
| Profile institution association (`profiles.licensee_id`) | association set | used by 4 read/write rules and `external_user_entity_ids`; cleared for the outgoing user by the DEF-E4-21 command, not by S16 |
| Point-of-contact mappings | active mapping | all routines read already test the active flag; no date fields exist; no change proposed |
| Legacy / canonical / dynamic roles | role rows | reconciled by the DEF-E4-21 command, not by S16 |

## One shared rule per store

- `entity_link_current(is_active, start_date, end_date)`: active, started, not ended.
- `entity_membership_current(status, effective_from, effective_to)`: approved, started, not ended.

## Changed objects (everything else in each routine is unchanged)

| Object | Link tests changed | Membership tests changed |
|---|---|---|
| `application_draft_save(uuid,jsonb,text,uuid)` | 0 | 1 |
| `can_access_review_entity(uuid,text,uuid)` | 1 | 0 |
| `can_read_fp_licensee(uuid,uuid)` | 1 | 0 |
| `can_read_license(uuid,uuid)` | 1 | 0 |
| `can_read_prudential_entity(uuid,uuid)` | 1 | 0 |
| `can_read_return_filed_row(uuid,uuid,uuid,uuid,uuid)` | 1 | 0 |
| `compliance_return_can_file(uuid,uuid,uuid)` | 2 | 2 |
| `create_application_draft(text,jsonb,uuid)` | 0 | 2 |
| `entity_access_is_member(uuid,uuid,boolean)` | 0 | 1 |
| `entity_external_read_access(uuid,uuid)` | 1 | 0 |
| `entity_license_entitlements(uuid)` | 0 | 1 |
| `entity_membership_capability(uuid,uuid,text)` | 0 | 1 |
| `entity_self_profile(uuid)` | 0 | 1 |
| `entity_structure_can_view(uuid)` | 0 | 1 |
| `entity_structure_overview(uuid)` | 0 | 1 |
| `external_user_entity_ids(uuid)` | 1 | 0 |
| `finalize_complaint_with_attachments(uuid,uuid[])` | 1 | 0 |
| `is_primary_user_of(uuid,uuid)` | 1 | 0 |
| `is_prudential_action_entity_user(uuid,uuid)` | 1 | 0 |
| `post_license_fp_overview(uuid)` | 0 | 1 |
| `prudential_visible_entities(uuid)` | 1 | 0 |
| `sec_user_memberships(uuid)` | 0 | 1 |
| `set_application_establishment_target(uuid,uuid)` | 0 | 1 |
| `wb_entity_member(uuid)` | 0 | 1 |
| `wb_membership_capability(uuid,text)` | 0 | 1 |
| `withdraw_application(uuid,text)` | 0 | 1 |
| `policy prudential_action_responses."par_read"` | 1 | 0 |
| `policy prudential_action_events."pae_read"` | 1 | 0 |
| `policy legacy_supervisory_plans."supervisory plans entity read"` | 1 | 0 |
| `policy legacy_supervisory_plan_actions."supervisory actions entity read"` | 1 | 0 |
| `policy post_license_acknowledgements."acknowledgements readable by staff and the filing entity"` | 1 | 0 |
| `policy post_license_effects."effect ledger readable by staff and the filing entity"` | 1 | 0 |
| `policy regulated_establishments."establishments readable by staff and owning entity"` | 1 | 0 |
| `policy regulated_establishment_events."establishment events readable by staff and owning entity"` | 1 | 0 |

## Reviewed and deliberately not changed

- Reporting and administration: `identity_integrity_report`, `entity_merge_preview`, `entity_merge_execute`, `people_access_entity_overview`, `entity_onboarding_activity`, `list_internal_users`, membership request / verify / approve / reject / revoke, access-request submit / review / decide / withdraw / authority. These list or manage records, including ended ones, for authorized staff; ended records stay available for reporting.
- `entity_access_request_authority`: its membership test is a restriction (an institution member may not act on its own request); a wider test is the safer side.
- Certification fixtures (`cert_v2_*`): frozen, untouched.
- **Not yet reviewed line by line:** `onboarding_overview`, `onboarding_journey_context`, `onboarding_registration_handoff_ready`, `onboarding_request_membership_by_token`, `registration_journey_register`, `get_application_list_page`, `get_my_licenses_page`, `resolve_return_form_version`.
- File-storage rule "license_certificates holder read": tests the active flag but not dates. Left unchanged for now; listed as a residual gap (expiry by date only).
- Backend functions `send-correspondence`, `manage-web-user`, `create-web-user`, `dispatch-notification-event`: read with service rights; `manage-web-user` deletes a removed user's links outright. Recipient binding in `send-correspondence` reads links - active test to be confirmed.

## Cancelled behaviour test (run 09:52 UTC, nothing kept)

Nine synthetic accounts against QA-E3 Registration Applicant Ltd, one transaction, deliberately failed at the end. Post-check: 0 synthetic accounts, 0 helper functions, routines unchanged.

Routines exercised: `entity_external_read_access`, `compliance_return_can_file` (for the institution and unspecified), `external_user_entity_ids`, `entity_access_is_member`, `entity_membership_capability`.

| State | Before (live today) | After S16 |
|---|---|---|
| Link active | read, file, listed | unchanged |
| Link inactive (ended) | **can file returns** | no access |
| Link expired (still flagged active) | **read, file, listed** | no access |
| Link future-dated | **read, file, listed** | no access |
| Membership approved, current | read, file, member, capability | unchanged |
| Membership revoked | **can file returns** | no access |
| Membership expired (still approved) | **can file returns** | no access |
| Membership future-dated | **read, file, member, capability** | no access |
| No link or membership | no access | no access |

## Still to do before applying

- Behaviour tests for the remaining 20 changed routines and the 8 read rules (those that read the signed-in user need a signed-in test session), including officer and Super Administrator branches before and after.
- Line-by-line review of the eight routines listed above.
- Decision on the file-storage rule.
- Apply-then-rollback check with hashes.
- Applied only together with DEF-E4-21.

## Update 2 Dec 11:30 UTC
- DEF-E4-21 was applied separately (migration 0046, deviation DEF-E4-25). S16 is now the open half; no Primary User replacement until it is applied.
- Eight-routine line review complete (no change needed; three display/readiness residuals).
- Third cancelled run: application_draft_save, new-application institution choice and pae_read expression behave as intended after S16.
- finalize_complaint_with_attachments cannot be measured until DEF-E4-24 is fixed.
- Remaining before applying: 17 routines, 7 read rules at row level, storage rule, officer/Super Administrator branches, apply-then-rollback hash check.

## Update 2 Dec 12:00 UTC - behaviour testing complete (still NOT APPLIED)
- All 26 routines, 8 read rules and the certificate file rule measured; officer and Super Administrator branches unchanged before/after. Detail and tables: `results/execution-2026-12-02-round2.md` section 2. Statements: `tests/s16-matrix-run.sql`, `tests/s16-run4-and-def-e4-24.sql`.
- Test identities are synthetic only; the genuine Super Administrator id was removed from the harness.
- DEF-E4-24 correction prepared in two variants (`sql/v7/def-e4-24-*`), null-safe, tested.
- Primary User containment prepared and tested (`sql/v7/s16-containment-*`), not applied.
- Remaining: owner approval to apply; the rollback file itself has not been executed (its text equals live by fingerprint).
