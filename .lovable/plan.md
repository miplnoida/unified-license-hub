# Approval package — blockers and module-level fixes (1 Dec 2026)

This is the single approval request your instruction asks for, not a new execution plan. Approving it releases every item below at once; testing starts in the same turn and continues until the 3:45 PM IST deliverables.

Everything stated here was confirmed by reading the live system today.

## A. Fixes to approve (five targeted rule changes, each with an undo file)

| Ref | Confirmed cause | Change | Existing records changed |
|---|---|---|---|
| DEF-E3-29 Complaint "Current step" | The step reader looks for a field `responded_at` that does not exist; the real field is `response_received_at` | Read the correct field | None |
| DEF-E3-30 New examination | The create routine never records the origin, so it defaults to "legacy unknown", which the guard refuses for all new examinations (16 governed, 14 legacy exist) | Create routine records the origin as "governed" | None |
| DEF-E3-32/33 Appeal visibility | Appeal lists are shown only to older-style staff roles; the test Approver holds licence view + approve and appeal view but is not recognised | Same rule already approved for variations: internal staff with licence view, within licence scope, never external users; older-style access kept | None |
| DEF-E3-31 Variation visibility | The test Analyst holds no licence permission at all; access comes only from the older-style "analyst" role, which has no scope check | Older-style access must also pass the licence scope check | None |
| DEF-E3-46 Incoming correspondence | When staff capture a received letter, the first message is stored as "outbound / staff / sent" | Staff capture of entity-facing correspondence is stored as inbound from the external sender, with no "sent" delivery evidence | None (COR-2026-000017 left as is, noted as pre-fix) |

Points to be aware of:
- DEF-E3-31: 21 of 29 older-style staff accounts hold no newer licence-view permission. They keep variation visibility only for licences inside their scope. Only one variation exists (the test one). If the Analyst still sees it after the fix, that will be reported as in-scope access, not marked resolved.
- DEF-E3-32/33: determination itself already requires licence "approve" and refuses the lodging officer; that is not changed.
- DEF-E3-37 (related-records panel) uses the same older check; not included unless you add it.

## B. Test-only setup to approve (QA institution only)

The setup screens for these need a Super Admin sign-in, which I do not have. On approval I add the equivalent test-only entries directly, each with an undo file. If you prefer the screens, do B1 and B2 yourself and tell me.

| Ref | Confirmed today | Setup |
|---|---|---|
| B1 Primary User | QA institution has 0 portal users and 0 memberships | Make the QA applicant account its Primary User, exactly as the "Assign Primary User" action does |
| B2 Supervisory scope | QA institution has 0 staff responsibility entries | One entry: QA Approver as lead supervisor of the QA institution |
| B3 Returns | The QA regulator has 0 return definitions | One QA-only return definition built from an existing form, with one obligation for the QA institution; no thresholds or ratios |
| B4 Post-licence service | Not yet confirmed whether a service applies to the QA category | Check first; add one QA-only service link only if none applies |
| B5 Documents (DEF-E3-45) | 22 document permissions exist; no role holds any | A temporary restricted role "QA Document Tester": view, upload, download, new version, edit details, classify, verify, accept/reject, link, audit view. Excluded: delete, retention, legal hold, bulk, publish, restricted view. Given to QA Officer (maker) and QA Approver (checker). No standard role changed. DEF-E3-45 stays open for production — which real roles get document access is your decision |
| B6 Fit & Proper declaration | No change needed. The email sender already refuses every QA address, and the request screen shows the secure link | Use the link in the browser as the individual |

Not proposed — rating components: the component list is empty for every sector in the system. Creating one would be inventing a methodology. Prudential approval and overall risk rating will be tested; component ratings stay "not configured" and are reported as a dependency unless you supply the official list.

## C. What runs immediately after approval

1. Save current versions and undo files, apply A and B, re-check that nothing outside the QA institution changed.
2. Browser journeys with the QA identities, in your priority order: portal access and user management → returns end to end → prudential independent approval → planning and thematic reviews → examination to closure → corrective actions → complaint through appeal determination → Fit & Proper declaration to decision → documents → fees with simulated payment → correspondence with entity reply → remaining configuration, reporting and authorisation cases.
3. Each action checked for persistence after reload, role refusal, scope refusal and downstream effect; email log checked after every batch (target 0 QA-originated external emails).
4. Tracker updated continuously; workbook and module report regenerated with all 123 features, 369 cases and 26 journeys reconciled, defects with cause and impact, fixes verified, dependencies, notification results, cleanup checklist, and GO/NO-GO per module.

Untested, screen-only or partial cases stay unmarked. AML-CLOSE-08, D2 and SEC-01 A/B/C are untouched. Nothing is published. No real payments.

## Technical details

- A1 `complaint_workflow_state`: `responded_at IS NULL` → `response_received_at IS NULL` (table `complaint_jurisdiction_info_requests`).
- A2 `examination_create`: add `origin_provenance = 'GOVERNED'` to the insert; column default `LEGACY_UNKNOWN` and trigger `examination_provenance_guard` unchanged.
- A3 `license_appealable_decisions`, `license_decision_appeal_view`: replace `is_internal_staff_user(auth.uid())` with `(is_internal_staff_user(uid) OR (sec_is_internal_user(uid) AND NOT has_external_role(uid) AND has_permission(uid,'license_management','view') AND can_read_license(uid,_license_id)))`.
- A4 `license_variation_case`: legacy branch becomes `is_internal_staff_user(uid) AND can_read_license(uid,_license_id)`.
- A5 `create_correspondence_thread` (17-argument version; the 11-argument version checked for the same pattern): for staff + entity-facing, `direction='inbound'`, `message_kind='external_inbound'`, author role "External sender", delivery status "received". Only constraint on messages is the direction list; display of the new delivery value verified in the browser.
- B1 mirrors `assign_primary_user` (read before applying); B2 one `entity_supervision_assignments` row; B3 `return_definitions` + form link + obligation; B5 one `sec_roles` row (internal/custom), 12 `sec_role_permissions`, 2 `sec_user_roles`.
- Undo: each function change has the current definition saved as `.rollback.sql` under `.lovable/reviews/`; each setup entry has a delete-by-id undo; all added to the cleanup checklist.
