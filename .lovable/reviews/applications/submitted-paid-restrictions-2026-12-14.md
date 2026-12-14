# Submitted or paid application restrictions

## Root cause verified
- `cancel_application` allowed draft, in_progress, submitted, query_raised and resubmission_requested without reading submitted_at or payment state.
- `application_applicant_can_edit` checked status/submitted_at but not completed payments or accepted offline declarations. `application_draft_save`, classification, application mutation policy and form-answer guards inherited that gap.
- Applicant menus offered the submitted edit-request journey as Edit; the request tab also exposed Cancel. Supporting-document upload controls on details checked terminal states only.
- Separate form pages, direct continuation/new-draft URLs and dashboard links did not all consume a payment-aware server action decision.
- The pre-existing form-response trigger covered entity_type application only, not post_license_application.

## Rule and conflicts resolved
| State | Direct Edit | Direct Cancel | Payment/final submission |
| --- | --- | --- | --- |
| Unsubmitted, unpaid draft/in_progress/pending_payment | Allowed | Allowed | Existing eligibility |
| Completed payment, accepted offline declaration pending Finance, or reconciliation | Refused | Refused | Allowed if still unsubmitted; existing payment commands decide outstanding amount |
| Submitted, including in_progress with submitted_at | Refused | Refused | Outstanding payment stays available; no second submission |
| Under review/approval, approved, rejected, cancelled/withdrawn | Refused | Refused | Existing financial/terminal rules |
| Officer-returned correction | Authorised correction only | Refused | Existing resubmission/payment rules |

Payment-before-submit is an existing required flow: locking answers must not prevent final submission. Paid drafts can save only navigation/declaration metadata, not answers, classification, licences or regulator fields. Trusted submit bookkeeping remains allowed. No fee and failed/abandoned payment attempts do not count as completed payment. Returned correction is an explicit exception even if paid/submitted.

Owner confirmed official withdrawal stays separate and available through the existing workflow. It has its own menu entry, not Edit or Cancel. View stays immutable. Withdrawal/refund/payment/approval commands were not rewritten.

## Changes and scope
- Caller-scoped batched action-state command shared by menus, details, pre-licensee dashboard and dashboard draft/required-form widgets.
- ApplicationEditGate protects initial/post-licence form URLs, continuation and new-application URLs carrying a draft ID. Includes dynamically generated forms and renewal/credit-union requests using these shared pages.
- Edit-request menu/tab removed for applicants; existing officer response panels preserved.
- Supporting-document controls require editable state. Initial/post-licence form answers and supporting metadata inserts, updates, replacements/removals enforce the server lifecycle rule while locking the owning application.
- Draft deletion and direct cancellation revalidate on the server. Cancellation menu also refreshes the policy before sending the command.
- Paid-but-unsubmitted completion uses `/applications/:id?mode=complete&tab=fees`; forms and uploads remain read-only, outstanding payments/final submission remain available. Submitted cases have Payment / receipts, not another Submit action.
- Applicant submission readiness on details reads the payment_state submission decision, accepting offline declarations and no-fee cases. Staff payment interpretation unchanged.
- Migrations 0114 and 0115 applied. Exact submitted SQL and original function bodies retained; rollback file prepared, NOT executed.

## Checks
- 144 tests passed across 11 files: owner/status actions, correction-only editing, missing/failed state, stale-tab rechecks, five edit entry points, staff gate preservation, existing initial-application guards, no-fee/payment declaration flow and migration contracts.
- Latest build OK.
- Browser: actual edit gate mounted with existing app providers and mocked action-state HTTP responses. All five submitted URL entry points refuse mounting answers; paid unsubmitted state exposes completion, not editing; draft/correction states permit editing. No live write; no runtime errors. Screenshots inspected.
- Live signed-out browser RPC checks: action-state read, draft save and cancellation all refused (42501). No genuine user account/session used.
- Read-only live table inventory: 28 unsubmitted drafts (1 paid); 8 unsubmitted in_progress (none paid); 2 submitted in_progress (both paid); 19 submitted (17 paid); 21 approved (all paid); 2 withdrawn (1 paid). No identifiers or answers exported.
- Direct execution of policy functions through the read-query tool was refused by the tool's restricted role. Did not weaken grants to make the test pass; live function definitions and source predicates were read instead. SQL policy execution as a signed-in applicant is NOT certified.
- Supplied screenshot host returned HTTP 520; the uploaded brief was readable and guided the change.

## Not verified / held
Signed-in normal browser journeys for draft edit/cancel, post-payment submission, accepted offline verification, submitted edit/cancel denial, correction save/resubmit, receipts/downloads and official withdrawal are NOT verified. The affected route opens Sign In in the available browser. Needs an approved existing synthetic applicant/officer session; no new/replacement accounts, genuine records, real payments or emails were used. No publication, scheduler activation or certification tracker/hold changes.

## Manual navigation (preview until authorised publication)
1. Sign in as an applicant with a safe test application. Open Licensing & Authorisation → Applications (`/applications`). Choose Pre-Licensing or Post-Licensing as appropriate.
2. Unsubmitted unpaid row: Actions → Edit opens `/applications/:id/continue?draft=:id&mode=continue`, or post-licence `/post-licensee/applications/:id/forms`. Actions → Cancel Application asks for confirmation. Test cancellation only on disposable synthetic records.
3. Submitted/paid/pending-Finance row: Actions should not show Edit or Cancel Application. View opens `/applications/:id?view=readonly`; forms/withdrawal reasons must not be editable.
4. Paid but unsubmitted: Actions → Complete payment / Submit → Payment tab. Review & Submit stays available after existing required forms/payment conditions are met; no editing or direct Cancel.
5. Submitted with outstanding payment: Actions → Payment / receipts. Complete an outstanding fee only on an approved safe test record; no second application submission.
6. Paste the application's `/continue`, `/forms`, post-licence `/forms`, `/applications/new?draft=:id` or `/pre-license/new?draft=:id` URL: restricted records show the requested refusal message and View application link, no editable answers.
7. Have an authorised officer return a synthetic record for correction through the existing workflow. Actions → Edit is restored; Cancel Application remains absent.
8. Actions → Withdraw Application opens the existing separate withdrawal workflow. View itself remains read-only; test withdrawal only with an approved disposable record.
9. Stale tab: open Edit on an unpaid draft, then submit/pay that same synthetic application in another tab using the normal workflow. Returning focus refreshes the gate; any stale save/cancel must be refused server-side.
