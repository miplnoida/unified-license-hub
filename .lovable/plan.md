# Approved package A1–A5 and B1–B6, with your corrections applied (1 Dec 2026)

Your approval and mandatory corrections of 12:52 IST are built in below. Nothing has been applied yet: I am still in planning mode and cannot change anything until you press Approve on this card. That press is the only step left — no further approval round follows, and execution and testing start immediately.

Everything stated here was confirmed by reading the live system today.

## A. Fixes to approve (five targeted rule changes, each with an undo file)

| Ref | Confirmed cause | Change | Existing records changed |
|---|---|---|---|
| DEF-E3-29 Complaint "Current step" | The step reader looks for a field `responded_at` that does not exist; the real field is `response_received_at` | Read the correct field | None |
| DEF-E3-30 New examination | The create routine never records the origin, so it defaults to "legacy unknown", which the guard refuses for all new examinations (16 governed, 14 legacy exist) | Create routine records the origin as "governed" | None |
| DEF-E3-32/33 Appeal visibility | Appeal lists are shown only to older-style staff roles; the test Approver holds licence view + approve and appeal view but is not recognised | Licence scope is enforced on both the older-style and the current staff route — neither can bypass it; external users excluded; direct refusals verified | None |
| DEF-E3-31 Variation visibility | The test Analyst holds no licence permission at all; access comes only from the older-style "analyst" role, which has no scope check | Both an authorisation (current licence view, or the older-style staff role) and licence scope are required; scope alone is never enough | None |
| DEF-E3-46 Incoming correspondence | When staff capture a received letter, the first message is stored as "outbound / staff / sent" | Only when staff explicitly use "capture received correspondence" is the message stored as inbound from the external sender with status received; every other path, including genuine outgoing messages and their delivery lifecycle, is unchanged; both versions of the routine and all callers verified | None (COR-2026-000017 left as is, noted as pre-fix) |

Points to be aware of:
- DEF-E3-31: 21 of 29 older-style staff accounts hold no newer licence-view permission, so the older-style role is kept as an entitlement to avoid removing existing access. The test Analyst holds only that older-style "analyst" role. If the Analyst can still read the variation after the fix, the entitlement is ambiguous and DEF-E3-31 is recorded as an open security defect, not resolved.
- DEF-E3-32/33: determination itself already requires licence "approve" and refuses the lodging officer; that is not changed.
- DEF-E3-37 and the other older-style panel defects are not changed; recorded, and raised only if they block an essential journey.

## B. Test-only setup to approve (QA institution only)

The setup screens for these need a Super Admin sign-in, which I do not have. On approval I add the equivalent test-only entries directly, each with an undo file. If you prefer the screens, do B1 and B2 yourself and tell me.

| Ref | Confirmed today | Setup |
|---|---|---|
| B1 Primary User | QA institution has 0 portal users and 0 memberships | Make the QA applicant account its Primary User, exactly as the "Assign Primary User" action does |
| B2 Supervisory scope | QA institution has 0 staff responsibility entries | One entry: QA Approver as lead supervisor of the QA institution |
| B3 Returns | The QA regulator has 0 return definitions | One QA-only return definition built from an existing form, with one obligation for the QA institution; no thresholds or ratios |
| B4 Post-licence service | Not yet confirmed whether a service applies to the QA category | Check first; add one QA-only service link only if none applies |
| B5 Documents (DEF-E3-45) | 22 document permissions exist; no role holds any | Two temporary roles so nobody can approve their own document. "QA Document Maker" (QA Officer): view, view entity, upload, download, new version, edit details, classify, link — 8 permissions. "QA Document Checker" (QA Approver): view, view entity, download, verify, accept, reject, audit view — 7 permissions. 12 distinct permissions of the 22 that exist, 15 entries in total; keys re-checked against the live list before insertion. Excluded: delete, retention, legal hold, bulk, publish, internal and restricted view. Self-verification is also tested as a negative. No standard role changed; DEF-E3-45 stays open for production |
| B6 Fit & Proper declaration | No change needed. The email sender already refuses every QA address, and the request screen shows the secure link | Use the link in the browser as the individual; expiry, identity check and access controls untouched; the link is never written to logs, the tracker or evidence |

Not proposed — rating components: the component list is empty for every sector in the system. Creating one would be inventing a methodology. Prudential approval and overall risk rating will be tested; component ratings stay "not configured" and are reported as a dependency unless you supply the official list.

## C. What runs immediately after approval

1. Save exact changes, current versions, affected-record lists and undo files; apply each change as one all-or-nothing step; re-check that nothing outside the QA institution changed. Setup is recorded separately from certification evidence.
2. Browser journeys with the QA identities, in your priority order: portal access and user management → returns end to end → prudential independent approval → planning and thematic reviews → examination to closure → corrective actions → complaint through appeal determination → Fit & Proper declaration to decision → documents → fees with simulated payment → correspondence with entity reply → remaining configuration, reporting and authorisation cases.
3. Each action checked for persistence after reload, role refusal, scope refusal and downstream effect; email log checked after every batch (target 0 QA-originated external emails).
4. Tracker updated continuously; workbook and module report regenerated with all 123 features, 369 cases and 26 journeys reconciled, defects with cause and impact, fixes verified, dependencies, notification results, cleanup checklist, and GO/NO-GO per module.

Untested, screen-only or partial cases stay unmarked. AML-CLOSE-08, D2 and SEC-01 A/B/C are untouched. Nothing is published. No real payments.

## Technical details

- A1 `complaint_workflow_state`: `responded_at IS NULL` → `response_received_at IS NULL` (table `complaint_jurisdiction_info_requests`).
- A2 `examination_create`: add `origin_provenance = 'GOVERNED'` to the insert; column default `LEGACY_UNKNOWN` and trigger `examination_provenance_guard` unchanged.
- A3 `license_appealable_decisions`, `license_decision_appeal_view` and A4 `license_variation_case`: predicate becomes `NOT has_external_role(uid) AND (is_internal_staff_user(uid) OR (sec_is_internal_user(uid) AND has_permission(uid,'license_management','view'))) AND can_read_license(uid,_license_id)`.
- A5 `create_correspondence_thread`: the 17-argument version gains one optional flag `_captured_inbound boolean DEFAULT false` (old signature replaced so existing 17-argument calls behave exactly as today). Only when the flag is true and the caller is staff on an entity-facing thread: `direction='inbound'`, `message_kind='external_inbound'`, author role "External sender", delivery status "received". The capture form (`IntakeForm`, its two callers) sends the flag. The 11-argument version and `post_correspondence_message` are read and left unchanged unless they show the same fault, which would be reported.
- B1 mirrors `assign_primary_user` (read before applying); B2 one `entity_supervision_assignments` row; B3 `return_definitions` + form link + obligation; B5 two `sec_roles` rows (internal/custom), 15 `sec_role_permissions`, 2 `sec_user_roles`.
- Undo: each function change has the current definition saved as `.rollback.sql` under `.lovable/reviews/`; each setup entry has a delete-by-id undo; all added to the cleanup checklist.
