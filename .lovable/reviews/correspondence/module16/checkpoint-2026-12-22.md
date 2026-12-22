# Module 16 checkpoint - 22 Dec 2026, 15:26 UTC (run stopped at the owner's credit check-in)

Accounts (all QA-registered, shared certification password): correspondence_officer, notification_administrator, licensee_primary_user / licensee_secondary_user (Meridian Commercial Bank Limited), qa-m04-primary (other institution), read_only, licensing_supervisor.

## Browser evidence gathered (not yet written to the workbook)
- T16-02 A/B/C: COR-2026-000023. Request sent, staff-only note hidden from the institution (screen and API), institution reply, officer close, reload, records and queue rows; other institution, signed-out, Read Only and institution close/post-after-close refused. Evidence: evidence/o3-o6.txt.
- T16-03 (largely done): template "regulator message sent (in_app)" edited, publish refused for an undeclared merge field, published as v4, event re-linked to v4, COR-2026-000024 notice delivered in-app to the institution's users with v4 wording, email withheld as test origin; other roles refused. Evidence: evidence/t1603_*.txt.
- T16-06-C: Channel Health opens for the Notification Administrator (not yet written up).

## Fixed
- 0281 any staff account (incl. Read Only) could close a thread -> needs correspondence or notification dispatch right; reopen needs approve. Rollback: 0281_rollback.sql.
- Correspondence Officer had no Close button (screen asked for a different right than the role holds).
- Institution saw a reply box on a closed thread.
- Entity case link did not record the institution as the linked case.
- Institution users were never notified of a regulator message on a staff-opened thread (dispatch-notification-event; recipients = users who can open the thread).
- 0282 edited wording on a published template could never be published. Rollback: ../../notifications/module16/0282_rollback.sql.
- 0283 Notification Administrator saw no events (read policy). Rollback: DROP POLICY "Notification staff read event configs" ON public.notification_event_configs.
- 0284 events using thread/complainant/assignee recipient rules could not be saved. Rollback: previous function body in migration history.
- Event save sent templates in the wrong shape (never saved); raw technical publish/save errors replaced.
- Notice links: retired /correspondence/manager?thread= address and institution audience now open the thread (test added, 5 pass).

## Not done
- After the last recipient change (profile institution) the notice was redeployed but not re-run.
- T16-03 write-up, T16-04 (delivery/bounce/retry), T16-05 (deadline warning/breach/escalation), T16-06-C write-up.
- Open: "Await response" needs correspondence edit, which the Correspondence Officer role lacks (sending a message already starts the clock). Institution members linked only through membership (no profile institution) cannot open institution threads - owner decision. Template pinned in the published state v4; QA threads COR-2026-000023/24 left in place.
