# PayPal Checkout for OLRAS fees

## Outcome
Applicants can pay an application fee with PayPal once a Super Administrator has set PayPal up and tested it. Until sandbox credentials arrive, QA accounts can use a clearly labelled "Simulate PayPal payment" that follows the same checkout, submission and Finance steps. Offline payment stays available throughout. Existing payments, receipts and the 26 older simulated payments are not touched.

## Decisions already made
- XCD fees are charged in USD at the fixed peg of 2.70 XCD per USD. The fee stays recorded in XCD; the receipt and payment detail show both amounts and the rate. Fees already in a currency PayPal accepts are charged as they are; any other currency stays offline only.
- Submission is unlocked by a PayPal-confirmed payment or an accepted offline declaration with proof. Creating an institution still needs application approval and Finance verification of the full amount, in either order.
- Switching or changing a gateway affects new payment attempts only.

## What gets built

### 1. Payment Settings (Super Administrators)
Replace the current display-only screen with a working one:
- PayPal set-up: Sandbox or Live, Client ID, Client Secret, Webhook ID, accepted currencies.
- Secrets are write-only: saved on the server, never shown again, never logged. The screen shows only "saved on <date>".
- Status panel: credentials saved, credentials check passed, webhook check passed, end-to-end test passed, online payment available or the exact reason it is not.
- "Check credentials" button (asks PayPal for an access token and confirms the Webhook ID exists and points at the OLRAS address).
- The webhook address to copy, the events to subscribe to, and the step-by-step PayPal set-up instructions on the screen itself.
- Enable / disable switch. Enabling is refused until the checks and one full test payment have passed.
- Everything is done on this screen; no code change or redeploy.

### 2. Paying with PayPal (applicant)
- "Pay Online" becomes "Pay with PayPal" and appears only when PayPal is available for that fee's currency.
- The server creates the PayPal order from the assessed outstanding amount; the browser never supplies an amount.
- After the payer approves in PayPal, the server captures the payment. Only a completed capture marks the fee paid.
- Returning from PayPal, approving without capture, or a pending capture shows "Payment not yet confirmed" and leaves the fee outstanding. Cancelling returns the applicant to the payment step with the attempt marked cancelled and Offline still offered.
- Reloading or pressing the button twice resumes the same attempt; it never creates a second order or a second charge.

### 3. Confirmation rules (server)
- Two accepted sources only: a successful server capture, or a signature-verified PayPal webhook for a completed capture.
- Each confirmation is matched to the stored attempt, PayPal order ID, charged amount and currency, and the gateway set-up that started the attempt. Any mismatch is recorded and refused.
- Duplicate webhooks and repeated capture calls are recorded once and change nothing the second time.
- Denied, failed or reversed captures leave the fee outstanding and are shown to Finance.
- If Finance places a confirmed payment under reconciliation, the original transaction is kept as is and no new PayPal or offline attempt can start for that fee.

### 4. "Simulate PayPal payment" (QA only)
- Shown only to registered QA accounts, on QA-origin applications, while the system is marked non-production. Refused on the server for everyone else and switched off entirely in production.
- Uses the same attempt, confirmation, submission and Finance steps through a server-controlled test adapter; the tester chooses the outcome: success, cancelled, pending, failed, duplicate confirmation.
- Every simulated attempt is labelled "Simulated" everywhere it appears, issues no official receipt number, posts nothing to the real ledger, sends no external email, and can never satisfy a fee on a genuine application.
- Note: preview and the live address share one database, so there is no separate QA database; isolation is enforced by these account, record and environment checks.

### 5. Finance and approval
- Finance sees PayPal payments with order ID, capture ID, charged amount, fee amount and rate, and uses the existing Verify Payment / Mark as Not Received / reconciliation actions.
- "Approved - Awaiting Payment Verification" continues to apply when approval comes before Finance verification.

## Checks before handing back
1. Automated tests for each rule: amount and currency match, peg conversion and rounding, browser return does not pay, pending does not pay, duplicate confirmation, gateway switch only affects new attempts, reconciliation blocks a second charge, simulation refused for non-QA accounts and genuine applications.
2. QA browser journey with existing QA accounts, simulated route only, checking saved results after reload: success, cancellation, pending, failed capture, duplicate confirmation, approval then Finance verification, Finance verification then approval.
3. Signed-out and wrong-role refusal checks on every new server entry point.
4. Hand-back report in two parts: evidence gathered now, and checks that still wait for real PayPal credentials (real order, real capture, real signed webhook). PayPal will be reported as "built, not yet verified" until those pass.
5. The sandbox activation checklist for you to follow when the credentials arrive.

## Technical details
- Database (one migration, additive only; exact SQL and rollback recorded): on `payments` add `gateway_order_id`, `gateway_capture_id`, `charge_amount`, `charge_currency`, `charge_fx_rate`, `charge_fx_basis`, `is_simulation`; unique index on (`gateway_config_id`, `gateway_order_id`). On `payment_gateway_configs` add credential-check and webhook-check outcome columns. A small governed table for fixed pegs (XCD/USD 2.70) so the rate is data, not code. Extend `payment_gateway_availability` (per-currency, requires credential check, webhook check and end-to-end test), `payment_attempt_start_online` (computes the charge amount, half-up to 2 decimals), and `payment_gateway_confirm_internal` (matches order ID, charge amount and currency, capture ID). `payment_gateway_set_active` refuses until checks pass. Simulation attempts are excluded by `payment_satisfies_requirement` for non-QA records, from receipt issue, ledger allocation and the notification dispatcher (QA origin already suppresses email).
- Secrets stay in `payment_gateway_credentials` (no client access; service role only) via the existing `payment_gateway_credentials_set_internal`. This is deliberate instead of a project secret or the PayPal connector, because you asked for set-up through the screen with no redeploy; calls therefore go directly to PayPal's API from server functions.
- New server functions, each verifying the caller's sign-in and scope in code, validating input with Zod, returning HTTP 200 with a result body per project convention:
  - `payment-gateway-admin` (Super Administrator: save credentials, check credentials, verify webhook registration, never returns secrets)
  - `paypal-create-order` and `paypal-capture-order` (applicant who may pay that application; `PayPal-Request-Id` fixed per attempt for safe retries)
  - `paypal-webhook` (no sign-in; accepts only events that pass PayPal's `verify-webhook-signature` with the stored Webhook ID; handles `PAYMENT.CAPTURE.COMPLETED`, `DENIED`, `PENDING`, `REVERSED`/`REFUNDED`, `CHECKOUT.ORDER.APPROVED` as information only)
  - `paypal-simulate` (QA-gated test adapter that feeds the same internal confirmation routine)
- PayPal environment is taken from the attempt's bound gateway set-up (sandbox or live host); Sandbox allowed only while non-production, Live only in production, as today.
- Browser: PayPal's JavaScript button loaded with the public Client ID returned by the server for the bound set-up; `LicenseePaymentPanel` and `PaymentDetail` updated; `PaymentSettings` rewritten.
- Audit entries for set-up changes, checks, enable/disable, attempts and confirmations, without secret values.
- No existing payment, receipt, application, role or regulator assignment is changed; AML/CFT freeze and other holds are unaffected.

## Not included
- Refunds through PayPal (deferred, as agreed earlier).
- PayPal for non-application fees (returns late fees, penalties) until this path is verified.
