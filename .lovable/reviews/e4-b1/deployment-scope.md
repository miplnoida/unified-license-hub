# E4 Batch 1 — deployment scope (2026-12-01)

Before-state: repository commit in `before-commit.txt`; previous source of every changed backend file in `before-functions/`.
Rollback for backend functions: restore the files from `before-functions/` and redeploy the seven functions below.

## Database
| Change | File | Undo |
|---|---|---|
| A1 reset switched off (one row) | a1-reset-guard.sql | a1-reset-guard.rollback.sql |
| B1 origin state: 2 additive fields, 1 check, 1 function replaced (migration 0033) | b1-origin-state.sql | b1-origin-state.before.sql + b1-origin-state.rollback.sql |

## Backend functions redeployed (7)
| Function | Change |
|---|---|
| send-notification | One origin decision for the direct and the queued email branch; signed-in sender is considered; held rows get status skipped + reason |
| dispatch-notification-event | Three-state origin instead of true/false; unknown is held with reason |
| send-registration-otp | Passes origin to the shared sender |
| create-web-user | Names the acting user when it asks send-notification to email credentials |
| send-correspondence | Origin decision before recording; non-genuine dispatch recorded as held, not sent |
| test-resend-email, test-smtp-email | Same gate before any provider call |

## Shared code
`_shared/qa-suppression.ts` (resolveEmailOrigin, originHoldCode), `_shared/email-provider.ts` (originBlock inside sendEmailWithFallback and sendViaSmtp), `_shared/qa-suppression_test.ts` (6 new offline tests, 11 total).

## Planned but not redeployed, and why
- notification-retry, notification-email-retry-worker: already withhold test-origin rows, and they send only through send-notification with the stored row id, which now makes the three-state decision.
- notification-failure-sweep: sends through dispatch-notification-event and the direct branch of send-notification; both now decide origin.
- notification-digest-run, run-scheduled-reports, toggle-user-status, evaluate-prudential-early-warnings: their request to send-notification carries neither `type: "email"` nor `action: "dispatch"`, so it reaches no email branch at all. No email can leave through them. Recorded as a functional finding (emails from these four are not delivered), not changed.

## Frontend
`src/components/correspondence/SendCorrespondenceDialog.tsx`: message shown when a dispatch is held.

## b2 (13:08 UTC)
- Migration 0034: origin stamp recognises test registrants and registrations. SQL `b2-origin-registrant.sql`, undo `b2-origin-registrant.rollback.sql` (function only, no data).
