# All-regulators sweep - backend functions (read-only inventory, 3 Dec 2026)

86 function folders read. Rule: staff may act on an institution only when assigned to every regulator of it (`sec_actor_covers_entity`), otherwise Super Administrator only.

| Class | Count | Functions |
|---|---|---|
| A - all regulators enforced | 3 (+1 after today's fix) | create-web-user, manage-web-user, toggle-user-status; list-web-users (fixed 3 Dec, was C) |
| E - institution's own user, membership verified | 2 | complete-password-change, verify-and-submit |
| N - system job, machine key, webhook or public endpoint with its own verification | 37 | sweeps, workers, digests, public-registry, public-complaint-intake, registration and OTP functions, developer-api, screening-sandbox, manage-api-key, manage-captcha, integration-test-connection, test-resend-email, test-smtp-email, bootstrap-break-glass-admin, cert-v2-user-fixtures |
| B - partial scope check (any one regulator, assignment, or caller-scoped read not proven all-regulators) | 8 | application-acknowledgement, conduct-360-ai-advise, conduct-intel-ai-advise, conduct-planning-ai-advise, conduct-reporting-ai-advise, generate-license-certificate, generate-report, send-correspondence |
| C - permission only, no institution scope on the target | 33 | add-application-remark, approve-pre-licensee, audit-export, bulk-intake, dispatch-license-certificate, document-extract, evaluate-application-sufficiency, evaluate-complaint-triage, evaluate-conduct-monitoring, evaluate-engine-rules, evaluate-prudential-early-warnings, evaluate-return-prudential, fp-ai-media-ingest, fp-cycle-scheduler, fp-monitoring-sweep, fp-screening-run, generate-application-ai-assessment, generate-prudential-ai-analysis, generate-return-analysis, generate-supervisory-ai-analysis, get-licensee-registration, notification-retry, notification-status, overdue-action-sweep, perform-license-action, perform-registration-workflow-action, perform-return-workflow-action, perform-workflow-action, preview-decision-documents, prudential-monitoring-sweep, resubmit-return, run-scheduled-reports, sign-license-certificate |
| D - any signed-in caller on the general path | 2 | dispatch-notification-event, send-notification |

Smallest correction for B, C and D: resolve the record's institution server-side and require `sec_actor_covers_entity(actor, institution) = true` before the read or write (for many-institution functions: per institution). The two dispatchers additionally need a permission on the human path, or to be limited to the workers.

Also noted: fp-ai-media-ingest and fp-screening-run take the acting user from the request instead of the verified caller; sign-license-certificate accepts licence and certificate ids independently; the shared helper's optional scope lets staff without an assignment through.

Not applied: 50 of 54 staff accounts have no regulator assigned, so these corrections would refuse almost every officer. Sequencing is in `consolidated-approval-v7.md` items 5 and 5b.
