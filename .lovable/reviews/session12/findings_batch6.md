# Batch 6 findings (read-only review; not every branch re-traced, see caveats)
Counts: READY 12, DEFECT 9, BLOCKED 5 (26 IDs).

## T16-02-A READY  /correspondence/inbox -> open thread (staff, notification_management + correspondence_management.approve). Create thread (IntakeForm, RFI type, linked case required), reply in ResponseComposer, "Close thread". Entity user replies at /entity/correspondence/:id. Read: correspondence_threads(thread_state,closed_at,close_justification), correspondence_messages(is_internal_note,is_draft,message_kind), correspondence_events. RLS corr_messages_read hides internal notes from entities and drafts from non-author non-staff.
## T16-02-B DEFECT  set_correspondence_thread_state only checks is_internal_staff (no permission), while UI needs notification_management.dispatch. Any internal staff can close/reopen via RPC. Fix: add `OR NOT has_permission(v_user,'notification_management','dispatch')` -> RAISE not_authorized (mirror correspondence_set_pending_response). Other negatives (missing body, closed thread, case_not_accessible, linked_case_required) enforced server-side.
## T16-02-C READY  as A; reload and re-login as entity; check events visible_to_licensee.
## T16-03-A DEFECT  No approve/version step exists: CorrespondenceTemplates.tsx (save ~l.60-85) writes straight to correspondence_templates (is_active only); send-correspondence stores template_id, no version snapshot/branding. Expected "correct version" cannot be evidenced. Fix: add version + status/approved_by columns, approve RPC, and send only approved templates, storing version in correspondence_dispatches.
## T16-03-B DEFECT  UI requires settings.edit (authorizedAction) but RLS "Internal staff manage correspondence templates" lets analyst/licensing_officer etc. insert/update/delete directly. Fix: replace policy with has_permission(auth.uid(),'settings','edit') for write, keep read for staff.
## T16-03-C DEFECT  follows from A (no version to reconcile). Dispatch (send-correspondence) records status 'sent' with no external send (gap COR-01); QA origin is correctly 'held'.
## T16-04-A DEFECT  Src/pages/admin/NotificationHistory.tsx:97-103 invokes notification-retry with {dispatch_id}; function (notification-retry/index.ts ~l.52) reads {log_id} -> returns ok:false "log_id required" with HTTP 200, UI shows "Retry queued". Fix: body {log_id: row.id}; read `data.ok` and toast data.error. Read back: notification_dispatch_log, correspondence_dispatches(status 'held', error_message), notification_event_queue.qa_origin.
## T16-04-B DEFECT  same cause (invalid retry silently reported success). Auth gate notification_management.dispatch is correct; QA rows return qa_suppressed.
## T16-04-C READY  /admin/notification-history, /admin/notification-channel-health (needs notification_management.view); read dispatch log and queue rows.
## T16-05-A READY  Set thread pending (ThreadDetail "Mark pending") or send outbound message; backdate response_due_at is DB-only so QA waits/owner adjusts; run correspondence_sla_sweep (warn at max(25% of SLA,4h); breach after due). Read sla_warned_at, sla_breached_at, correspondence_events 'SLA Monitor', notification_event_queue(event correspondence.sla_*). SUSPECT: could not read cron.job; confirm sweep is scheduled.
## T16-05-B READY  closed threads and non-pending are skipped; counters reset on reply.
## T16-05-C READY  persisted columns + events + queue.
## T16-06-C READY  /profile notification preferences (notification_preferences_save RPC, system-required locks) and /admin/notification-channel-health.
## T17-01-A BLOCKED  owner must supply FILE_SCAN_PROVIDER_URL (+KEY) and activate the process-queue scheduler (DEF-E3-53). Live: 21 file_uploads pending_scan in 30 days. Code is fail-closed (scan_error).
## T17-01-C BLOCKED  same.
## T17-02-A READY  Owner uploader (document version uploader / DocumentGroupList history). Classify needs document_management.classify. Checksum sha256 computed client-side; old versions kept in document_versions. Read document_versions, document_groups.current_version_id, document_action_logs.
## T17-02-B READY  dms_assert_can_manage forbids non-permitted; review fields trigger blocks owner self-verifying.
## T17-02-C READY.
## T17-03-A BLOCKED  DEF-E3-45: document_management granted only to qa_document_maker (8) and qa_document_checker (7) roles; owner must define standard role grants. Note SUSPECT: storage policy sec_secure_document_readable for staff needs licensee/audit/application/complaint/returns view, not document_management, so a pure document role may see register rows but fail download.
## T17-03-C BLOCKED  same.
## T17-04-A DEFECT  No UI/RPC to place or release a legal hold or approve disposal: src has no document_holds/disposal writers; only trigger document_holds_sync_group_status exists. DocumentDetail only displays holds and blocks archive/delete. Fix: add dms_place_hold / dms_release_hold / dms_request_disposal / dms_approve_disposal RPCs (permission-checked, audited) and dialogs.
## T17-04-B DEFECT  Hold is not enforced at table level: RLS doc_groups_delete_own_or_staff / update allow owner or any internal staff direct DELETE/UPDATE, and document_groups triggers have no hold guard (only dms_soft_delete checks). Fix: BEFORE DELETE trigger raising when legal_hold_status='on_hold' and revoke direct DELETE from authenticated.
## T17-04-C DEFECT  follows from A/B.
## T17-05-A BLOCKED  needs a scanner provider to simulate outage; code verified fail-closed (scan_error, no release; src/test/fileScanWorker.test.ts).
## T17-05-B READY  file_upload_record_scan rejects non-worker callers and clean without provider.
## T17-05-C READY  read file_uploads.scan_status/is_quarantined and dms_version_scan_clean.

## Defects to fix (by impact)
1. T17-04-B document hold bypass via direct RLS delete/update.
2. T17-04-A/C hold and disposal functionality missing.
3. T16-02-B thread state RPC lacks permission check.
4. T16-04-A/B retry sends wrong key and reports false success.
5. T16-03-B template write RLS broader than screen permission.
6. T16-03-A/C no template approval/version.
Caveats: cron schedule and live end-to-end run not verified; no data written.
