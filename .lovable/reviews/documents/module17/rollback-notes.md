# Module 17 — rollback notes (2026-12-23)

Database changes 0303–0313, in order. Forward SQL for each is in `sql/`. To undo, apply in reverse order.

| Change | Undo |
|---|---|
| 0313 unreleased files closed at the file store | Re-create `sec_secure_document_readable` from 0306 (drop the "File check" block); the index may stay. |
| 0312 registered files cannot be removed | Re-create `dms_storage_path_protected` from 0305 (without the `dms-ingest` condition). |
| 0311 holds and trail are regulator records | Re-create `dms_get_document` from 0305; restore the three read policies from 0304/0305 (`dms_can_view_document(document_group_id)` only; trail: owner or `is_doc_staff`). |
| 0310 document rows follow source right | Re-create `dms_staff_module_reader` and the `doc_groups_select_own_or_staff` policy from 0304/0307; drop `dms_staff_reads_source`. |
| 0309 activity trail accepts records actions | Re-add the earlier action list (only if no row uses a new action). |
| 0308 staff can file against institution | Re-create `dms_ingest_begin`, `dms_link_record` with `can_current_user_access_licensee`; drop `dms_actor_covers_entity`. |
| 0307 staff scope uses institution read rule | Superseded by 0304 text; not recommended (staff never matched the earlier rule). |
| 0306 document download gate | Drop `dms_record_download`; re-create `sec_secure_document_readable` without the `dms-ingest` block. |
| 0305 retention, hold, disposal | Drop trigger `trg_document_groups_retention_dates`, functions `dms_place_hold`, `dms_release_hold`, `dms_disposal_propose`, `dms_disposal_decide`, `dms_storage_path_disposed`, `dms_storage_path_protected`; restore `dms_classify`, `dms_restore`, `dms_get_document`, `dms_version_scan_clean` and the `secure_documents_delete` storage policy from their earlier text; `document_disposal_requests` may be kept (history). Retention dates filled in for existing documents may stay. |
| 0304 document scope and guards | Drop triggers `trg_document_groups_governed_guard`, `trg_document_versions_immutable_guard`; restore `dms_can_view_document`, policies `doc_groups_select_own_or_staff`, `doc_groups_delete_own_or_staff`, `document_holds_staff_read/_write` and the `document_holds` grants. |
| 0303 file check worker | `sql/m17_file_check_worker.rollback.sql` (unschedules the hourly run, drops the queue commands and settings, restores the enqueue trigger without the wake-up). |

Functions: `file-scan-worker` (new; delete to undo), shared `fileInspection.ts`, `fileScanJob.ts`.
Files released by the built-in check keep their verdict after a rollback; to return them to waiting:
`UPDATE file_uploads SET scan_status='pending_scan' WHERE scan_provider='built-in-content-check';`

Test set-up left in place (QA only): roles `qa_document_maker`, `qa_document_checker`, `qa_m17_records_officer`, `qa_m17_disposal_approver` (assigned to nobody); eight documents DOC-2026-000368 to -000374 filed against Soufriere Credit Services Ltd (QA institution).
