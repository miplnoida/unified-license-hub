# Payment workflow, end to end

## What you will get

1. **Payment Settings that work.** A Super Administrator can save several gateway set-ups, each marked Test or Live, and switch on exactly one for the whole platform. Keys are typed once, stored on the server and never shown again. Switching gateway affects new payment attempts only; attempts already started keep their gateway, references and history.
2. **Two ways to pay, one per attempt.** Applicants, pre-licensees and licensees choose Online or Offline for applications, post-licence services and penalties. The amount and currency always come from the server's fee assessment.
   - Online is shown as "Unavailable" until a supported gateway is configured and switched on. No proof upload.
   - Offline keeps today's methods (bank transfer, cheque, manager's cheque, demand draft, cash) and adds Wire transfer as its own method, with cheque number or transaction reference, bank name, payment date and a mandatory proof file. The declaration is only accepted once proof is attached, and then waits for Finance.
3. **Finance review.** A Payment Details action in the application list, and the same review on service and penalty records: itemised fees, outstanding balance, payment history, and the gateway confirmation or the offline proof. Finance can **Verify Payment** or **Mark as Not Received** (reason required). No Reject action; refunds stay out of scope. Not Received on an offline declaration leaves the fee outstanding so the payer can pay again. A payment the gateway has confirmed is never erased or overwritten: if Finance finds a discrepancy it is placed "Under reconciliation", and the payer cannot be charged a second time until Finance resolves it.
4. **Three separate questions, answered separately on the server.**
   - *Can it be submitted?* Yes once the gateway confirms payment, or an offline declaration with proof is accepted. This says nothing about the money having arrived.
   - *Is it settled?* What the gateway or the bank evidence says about the payment.
   - *Is it Finance-verified?* Only Finance's decision, and only when the full payable amount is verified.
   Where approval creates an institution, it needs application approval **and** Finance verification of the full payable amount, in either order. Approval first shows "Approved — Awaiting Payment Verification". Retries or simultaneous approvals can never create a second institution, receipt or notice. Zero-fee applications behave as today.
5. **Notices and history.** Email and in-app notices when Finance verifies or marks not received, using the existing templates with payment and application details. Every gateway change, payment step, proof upload, Finance decision, notice and institution creation is recorded with who, when, which record and the outcome. No keys in the history.

## What exists today (confirmed by reading the code and database)

- `/settings/payments` is a static screen: the provider list, keys and Save button are not connected to anything.
- "Pay online" in New Application calls `complete_or_get_application_payment`, which marks a payment completed with method `simulated`; it is already refused in a production environment. All 37 existing payments are completed (11 online, 26 simulated).
- Offline payment exists (`submit_offline_payment`, `OfflinePaymentDialog`) with five methods including cash; proof is attached after the declaration is recorded, not before.
- `verify_offline_payment` is limited to admin / super admin and has approve or reject.
- `verify-and-submit` requires a completed payment plus `application_has_settled_payment`; a pending offline declaration does not allow submission today.
- Institution creation is queued by a trigger the moment an application becomes approved, with no Finance condition.
- Penalties: staff record payments in `enforcement_penalty_payments`; there is no payer-facing penalty payment.

## Reporting

After each group I report the evidence for that flow (what was exercised, what was read back) and, at the end, the remaining provider dependencies.

## Build order

1. **Trace and pin** the remaining paths not yet read in full: post-licence payment step, `application_payment_verify`, `provision_application_entity` and the provisioning queue's uniqueness, `trg_notify_payment`, and the penalty obligation screens. Adjust later steps to reuse what is there.
2. **Gateway configuration** (database + Payment Settings screen + server function for saving keys and switching).
3. **Payment attempts**: record the chosen mode, the gateway used, gateway status and Finance status separately on each attempt.
4. **Offline flow**: three methods, proof-before-acceptance, in the application wizard, post-licence forms and penalty records.
5. **Online flow**: provider-neutral start and confirmation functions; Online stays unavailable until a real provider is added.
6. **Submission gate** updated in every entry point.
7. **Finance review** screen parts and the two decisions.
8. **Institution creation gate** on approval + Finance verification.
9. **Notices and history.**
10. **Tests and browser journeys**, then the summary report.

## Choices I am making (tell me if any is wrong)

- **Who is Finance:** a new "Payment verification" permission, checked on the server and limited to the regulator that owns the application, service or penalty. It is not given to any existing role automatically; Super Administrators have it. For testing I will use a temporary QA-only role and remove it afterwards.
- **Offline methods:** all existing methods stay; Wire transfer is added as a separate method. Proof is mandatory for every method.
- **Penalties:** this covers monetary penalties from enforcement cases. Late-filing fees on returns are not included.
- **Existing payments:** none of the 37 existing payments, receipts or applications is changed. Applications already approved are not re-checked.
- **Emails:** notices are checked in the queue and in-app only; QA addresses stay held, no real email is sent.
- **Live provider:** no provider is wired in. Online stays unavailable until a supported provider is added, configured and has passed a recorded test; saving a gateway set-up alone does not switch Online on. Live-provider testing will be reported as pending until you give a provider, currencies and test keys.
- **AML/CFT freeze, D2, SEC-01, Apex memberships, Primary User containment:** untouched.

## Technical details

**Database (additive migrations, each with rollback notes)**
- `payment_gateway_configs` (`tested_at`/`tested_by` set only by a passed server-side provider test; availability requires active + supported adapter + tested; provider code, label, environment `sandbox`/`live`, non-secret settings, supported currencies, `is_active`, created/updated by). Partial unique index so only one row is active. Read: `settings.view`; no direct writes.
- `payment_gateway_credentials` (config id, encrypted values): no grants to `anon`/`authenticated`, service role only, same pattern as `captcha_secrets`.
- RPCs `payment_gateway_save`, `payment_gateway_activate`, `payment_gateway_deactivate` (super admin, second-factor gate, audit without secret values); `payment_gateway_availability()` for payers (returns available / reason only).
- `payments` new nullable columns: `mode` (`online`/`offline`), `subject_type` + `subject_id` (application, service request, enforcement penalty), `gateway_config_id`, `gateway_environment`, `gateway_status`, `gateway_reference`, `gateway_confirmed_at`, `finance_status` (`pending`/`verified`/`not_received`), `finance_decided_by/at`, `finance_reason`. Existing columns and rows unchanged; `verification_status` kept for history.
- `payment_gateway_events` (provider event id unique, payment id, verified payload digest, outcome) so duplicate confirmations are no-ops.
- `payment_attempt_start(_subject_type, _subject_id, _mode)`: resolves amount/currency from `fee_assessment_ensure` (or the penalty obligation), refuses a second open attempt, stamps the active gateway on online attempts.
- Offline: `submit_offline_payment` replaced by a two-step server flow — `offline_payment_draft` (details validated, existing methods kept and `wire_transfer` added as a distinct value, duplicate reference check kept) then `offline_payment_declare`, which refuses unless a proof row exists in `payment_attachments` and only then sets `pending_verification`. Old signature kept but routed through the same rule so no path accepts a declaration without proof.
- `payment_gateway_confirm_internal` (service role only): accepts only when reference, amount and currency match the attempt; idempotent on event id; never accepts `simulated` in production (existing `payment_satisfies_requirement` kept).
- Three separate server predicates, never derived from one another on the client:
  - `payment_submission_eligible(subject)` — outstanding covered by gateway-confirmed attempts plus accepted offline declarations with proof whose `finance_status` is `pending` or `verified`; `not_received` never counts. Used by `verify-and-submit`, `submit_application`, post-licence submit and the duplicate-submission guard.
  - `application_has_settled_payment` — keeps its current meaning (settled money; simulated never counts in production) and stays the rule for licence issue paths that use it today.
  - `payment_finance_verified_in_full(subject)` — sum of Finance-verified amounts ≥ full assessed payable (after approved waivers). The only payment input to institution creation.
- Gateway-confirmed attempts are immutable in their gateway fields (guard trigger). Finance cannot mark them Not Received; `payment_finance_decide` offers `verify` or `flag_discrepancy` (reason required) for them, setting `finance_status = 'under_reconciliation'`. While any confirmed attempt for the subject is `pending` or `under_reconciliation`, `payment_attempt_start` refuses a new online or offline attempt for the covered amount (no second charge); Finance resolves with `verify` or a recorded shortfall that reopens only the unpaid difference.
- `payment_finance_decide(_payment_id, _decision, _reason)`: permission + regulator scope, row lock, one decision per attempt (repeat calls return the stored outcome), reason required for `not_received` / `flag_discrepancy`, receipt issued once per payment via existing `issue_payment_invoice` under a unique key, notices queued with a per-payment-per-decision dedupe key, audited. `verify_offline_payment` reject path disabled and delegated to this.
- Institution creation: `licensing_provisioning_enqueue` gains a guard — application approved AND (no fee OR `payment_finance_verified_in_full`). Called from the existing approval trigger and from `payment_finance_decide`; advisory lock per application plus the queue's unique key and `provision_application_entity`'s existing-entity check give exactly-once. Read-only `application_provisioning_state` supplies "Approved — Awaiting Payment Verification" to list and detail.
- Notification events `payment.finance_verified`, `payment.finance_not_received` with templates and variables (payer, reference, amount, currency, application/service/penalty number, reason), email + in-app through `notification_event_queue`.

**Server functions**
- `payment-gateway-admin`: saves credentials (never returned), caller token + super admin + second-factor gate.
- `payment-initiate`: starts an online attempt through the adapter of the stamped gateway.
- `payment-gateway-webhook`: public, verifies the provider signature in the handler, then calls `payment_gateway_confirm_internal`.
- `_shared/paymentGateway/`: adapter interface (`createCheckout`, `verifyWebhook`, `fetchStatus`) and an empty registry; a fixture adapter lives only in tests.

**Screens**
- `PaymentSettings.tsx` rebuilt: list, add/edit, Test/Live badge, activate with confirmation, history.
- New shared `PaymentModeStep` used by `NewApplication.tsx`, `PostLicenseApplicationForms.tsx` and the penalty obligation view; `OfflinePaymentDialog` updated; simulated "pay now" path removed from payer screens.
- `PaymentReviewPanel` (reusing `ApplicationFinancePanel`, `PaymentAttachments`) opened from Applications list "Payment Details", service request detail and enforcement case; Verify / Mark as Not Received behind `PermissionGate` on the new permission.
- Status label added to `applicationStatus.ts`, list, detail and dashboards counts.

**Tests**
- Database tests in rolled-back transactions: single active gateway, gateway switch with a pending attempt, proof required, amount/currency mismatch refused, duplicate confirmation, not received leaves balance, discrepancy on a confirmed payment blocks a second attempt and keeps the gateway record, partial verification does not create an institution, repeated/simultaneous decisions produce one receipt and one notice, role and regulator scope refusals, both approval orders, concurrent approval + verification creates one institution, zero-fee unchanged, penalty payment.
- Unit tests for the mode step, labels and adapter registry.
- Browser journeys as payer, Finance officer, approver and Super Administrator with reload checks, using controlled QA records only.

**Memory / rules to record on approval**
- Update the payment workflow memory: submission allowed on accepted offline declaration; full Finance verification plus approval needed before institution creation; no Reject; existing offline methods plus wire transfer; confirmed gateway payments are never overwritten and block a second charge during reconciliation.
- AGENTS.md: payment acceptance is decided only by the server settlement rule; gateway credentials live only in the service-role table.
