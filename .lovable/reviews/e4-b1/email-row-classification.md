# E4 Batch 1 — email delivery log classification (read-only, 2026-12-01 13:34–13:40 UTC)

Source: `notification_dispatch_log`. No row was changed, retried or deleted.

## Totals at time of reading
delivered 21,127 · sent 8,906 · bounced 1,121 · processing 800 · skipped 617 · failed 205.

## A. 800 `processing` rows — stuck, abandoned, not retryable
| Property | Value |
|---|---|
| Channel | email (800/800) |
| Recipients | 10 internal staff accounts, all `@mishainfotech.com`; none QA, none external |
| Activity | `prudential_action_overdue` 782 (5 Nov–1 Dec, still growing, 34 in December, newest 1 Dec 06:41 UTC); `workflow.sla_escalation` 8 (Sep); `system_health.integration_failure` 4 (Aug); single rows: conduct digest, conduct action overdue, ai.critical_insight, user.role_changed, prudential_breach_detected, conduct_complaint_created |
| State | `QUEUED`, attempts 0, retries 0, never claimed, no next attempt, no provider message id, no "sent to provider" time, no error |
| Cause (source) | `dispatch-notification-event` sets the row to `processing` and hands it to `send-notification`; the terminal status was never written back |
| Delivered? | Not provable either way: no provider acceptance is recorded. Treated as **not confirmed delivered** |
| Retry path | None. `claim_email_retry_batch` takes only `status = 'failed'`. No job selects `processing` rows |
Classification: **stuck-and-abandoned, genuine internal notices**. Logged as DEF-E4-04 (genuine overdue-action emails are not confirmed delivered; about 26 new rows per day).

## B. 205 `failed` rows — none retryable
| Group | Rows | Channel | Period | Cause | Retryable by a job? |
|---|---|---|---|---|---|
| Missing template values (`unresolved_required_placeholder`: receipt_number 58, application_number 30, licensee_name 16, entity_name 16, reviewer_name 9, renewal fields 16) | 145 (72 email + 73 in-app) | both | Aug–3 Nov | Template variable not supplied by the event | No. State `RETRYING`, next attempt overdue, but recipient address is empty and the claim requires an address; in-app rows are never claimed by the email worker |
| In-app record refused (`notifications` user reference) | 59 | in-app | Nov | Recipient account no longer exists | No |
| Statement timeout | 1 | in-app | Oct | Database timeout | No |
All 205 have no recipient address. Newest failed row: 3 Nov 11:02 UTC.
The earlier "72 failed" figure was the email-channel subset; 205 is all channels.

## C. 617 `skipped` rows — reconciled
| Reason | Rows | Assessment |
|---|---|---|
| `no_recipient_resolved` | 347 (345 in-app, 2 email) | Event had no resolvable recipient; correct to skip, but indicates events configured without recipients |
| `qa_suppressed` | 170 (email; 68 Nov, 102 Dec) | Test-origin emails held — the safeguard working |
| `no_email` | 59 (email, Nov) | Recipient has no address; correct |
| `direct_email_in_app_unsupported` | 24 (in-app) | Address-only recipient cannot receive in-app; correct |
| `qa_cleanup_cancelled` | 17 (4 email, 13 in-app) | Set by the approved E3 cleanup |
None should have been sent. Skipped rows are never claimed by a retry job.

## D. Retry and resend paths
| Path | Trigger | Can it pick up A, B or C? | Origin check in front? |
|---|---|---|---|
| `notification-email-retry-worker` | scheduled every 2 min (active) | No: needs `failed` + email + address present + attempts < 5 + not poisoned; zero rows qualify | Yes (withholds test-origin rows; sends only through `send-notification`) |
| `notification-retry` | a person pressing Retry on one row (needs sign-in and permission) | Yes, any single row a person selects | Yes for test-origin; a genuine row would be re-sent. **Not used in E4** |
| `notification-failure-sweep` | scheduled | Does not re-send rows; raises a health alert when failures pass a threshold | Yes |
| `notification-event-queue-worker` | scheduled every minute | Only `pending` queue events; all 4,529 queue events are `dispatched` | Yes |
| `process-notification-outbox` | worker | Only `pending` outbox rows (1 pending, 9 dead, 8 sent — unchanged from E3) | via `send-notification` |

**Result: no uncontrolled automated retry path exists for the historical rows.** The only way to re-send one is a deliberate manual Retry, which is not used.
