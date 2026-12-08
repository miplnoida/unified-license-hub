# PayPal Checkout for OLRAS fees

## Outcome
Applicants can pay an application fee with PayPal once a Super Administrator has set it up, tested it and switched it on. Offline payment stays available throughout. Existing payments, receipts and the 26 older simulated payments are not touched.

## Three milestones, reported separately
1. **QA simulation** (built and evidenced now, no credentials needed).
2. **Real PayPal sandbox verification** (when sandbox credentials arrive: set-up and verification on the settings screen only, no code change).
3. **Live readiness** (separate live credentials, live webhook check; not claimed until done).

PayPal is reported as "built, not yet verified" until a real sandbox capture and a signed webhook have passed.

## Agreed scope
- PayPal ships first for application fees only.
- Offline payment and Finance verification for post-licence services and penalties stay in scope and keep working as they do today.
- Finance decisions keep the template-driven email and in-app notices.
- XCD fees are charged in USD at the fixed peg of 2.70 XCD per USD.
- Submission is unlocked by a PayPal-confirmed payment or an accepted offline declaration with proof. Creating an institution needs approval and Finance verification of the full amount, in either order.

## What gets built

### 1. Payment Settings (Super Administrators)
- PayPal set-up: Sandbox or Live, Client ID, Client Secret, Webhook ID, accepted currencies. Secrets are write-only; the screen shows only "saved on <date>".
- Sandbox and Live are separate set-ups with separate credentials and separate checks; passing sandbox never counts towards live.
- On-screen webhook address, the events to subscribe to, and step-by-step PayPal instructions.
- "Check credentials" and "Check webhook registration" buttons.
- **Sandbox test checkout**: a Super Administrator picks a QA application and runs a real PayPal sandbox payment from this screen while payer checkout is still off for everyone else. The successful capture and the signed webhook for it are recorded against that exact set-up version.
- Status panel per set-up: credentials saved, credentials check, webhook check, test capture recorded, signed webhook recorded, available to payers or the exact reason not.
- "Enable for payers" is refused until all checks for that set-up version have passed. Changing credentials creates a new version that must be tested again.
- Because preview and the live address share one database, test access is granted to the QA account and QA application named in the test, without changing the environment or anything other users see.

### 2. Paying with PayPal (applicant)
- "Pay with PayPal" appears only when PayPal is available for that fee.
- The server creates the order from the assessed outstanding amount; the browser never supplies an amount.
- Only a completed server capture or a verified webhook marks the fee paid. A browser return, an approval or a pending capture never does.
- A second attempt cannot start while the first has a capture pending or an unknown outcome; cancelling in the browser alone does not unlock one. The first attempt is reconciled with PayPal first (the server asks PayPal for the order's actual state) and only a definite "not paid" outcome opens a new attempt.
- Reloading or double-clicking resumes the same attempt.

### 3. Attempts survive set-up changes
- Each attempt is bound to the set-up version, environment, and quoted amounts that started it.
- After a gateway switch or credential change, the earlier version stays usable for confirming and reconciling its own in-flight attempts; it is only closed to new attempts.

### 4. Webhook behaviour
- No OLRAS sign-in; the event is trusted only after PayPal's signature check passes using the Webhook ID of the set-up version concerned.
- Success response only after the verified event is durably saved, or recognised as already processed.
- Temporary processing failure returns a retryable error so PayPal redelivers. Failed signature checks are refused and logged without the payload.
- Saving and applying are two tracked steps. An event that was verified and saved but whose processing then failed stays marked "saved, not applied"; PayPal's redelivery (or the reconcile action) applies it then, exactly once. Only an event already applied is treated as a duplicate and changes nothing.
- Events are applied in a safe order: a completion event arriving after a reversal, refund or Finance reconciliation hold is recorded for Finance but cannot clear the hold or mark the fee paid again. Only Finance releases a hold.

### 5. Fee balance and PayPal charge kept apart
- Each attempt locks three values: the original fee amount (e.g. XCD), the rounded USD charge, and the rate.
- Confirmation matches the PayPal order, the USD charge and its currency exactly.
- On Finance verification the original XCD amount is cleared exactly; PayPal's own fee is recorded separately and never reduces the applicant's balance.
- A later PayPal reversal or refund keeps the original transaction, flags it for Finance reconciliation and blocks a new charge until Finance decides. An institution already created is preserved; nothing is undone automatically.

### 6. "Simulate PayPal payment" (QA only)
- Registered QA accounts, QA-origin applications, non-production only; refused on the server otherwise.
- Same attempt, confirmation, submission and Finance steps through a server-controlled test adapter with a chosen outcome: success, cancelled, pending, failed, duplicate confirmation, later reversal.
- Labelled "Simulated" everywhere, no official receipt number, nothing posted to the real ledger, no external email, never satisfies a genuine fee.

## Checks before handing back
1. Automated tests per rule: amount/currency matching, peg rounding, browser return and pending do not pay, cancel does not unlock while outcome unknown, duplicate confirmation, old version still confirms after a switch, reversal goes to reconciliation, XCD cleared exactly with PayPal fee separate, webhook response codes, simulation and sandbox test refused for non-QA accounts and genuine applications.
2. QA browser journey (simulation, existing QA accounts), re-checked after reload: success, cancellation, pending, failed capture, duplicate confirmation, approval then Finance verification, Finance verification then approval.
3. Proof, by automated test and in the QA journey, that (a) a verified webhook saved before a processing failure is retried and applied exactly once (one payment update, one receipt, one notice per channel), and (b) a late completion event cannot clear an open reversal or reconciliation hold.
3a. Evidence that retries and simultaneous actions produce exactly one receipt, one institution and one notice per channel.
4. Offline and Finance journeys for post-licence services and penalties re-checked for no regression.
5. Refusal checks, signed out and wrong role, on every new server entry point.
6. Hand-back report under the three separate milestones (QA simulation, real PayPal Sandbox verification, Live readiness), with the sandbox activation checklist. Once Sandbox credentials arrive, the remaining Sandbox work is configuration and verification through Payment Settings only.

## Technical details
- One additive migration (exact SQL and rollback recorded):
  - `payment_gateway_config_versions` (immutable snapshot per credential/setting change: environment, client id, webhook id, credential row, check outcomes, test capture id, test webhook event id, status open/closed-to-new); `payment_gateway_credentials` keyed per version, still no client access.
  - `payments`: `gateway_config_version_id`, `gateway_order_id`, `gateway_capture_id`, `fee_amount`/`fee_currency` (locked original), `charge_amount`, `charge_currency`, `charge_fx_rate`, `gateway_fee_amount`, `gateway_fee_currency`, `is_simulation`, `is_gateway_test`; unique (`gateway_config_version_id`, `gateway_order_id`).
  - Fixed-peg table (XCD/USD 2.70) so the rate is data.
  - `payment_gateway_events`: store verified event id, version id and processing state (`received` → `applied` / `refused`), applied under a row lock on the payment so one event is applied once; `payment_gateway_confirm_internal` refuses to change a payment whose `finance_status` is under reconciliation or that has an open reversal, recording the event as `held_for_finance`.
  - Routines extended: `payment_gateway_availability` (per currency and per version checks), `payment_attempt_start_online` (locks quoted amounts; refuses while an earlier attempt is pending/unknown), `payment_gateway_confirm_internal` (matches order, charge amount, currency, version), new `payment_gateway_reversal_internal` (sets Finance reconciliation, no entity change), new `payment_gateway_test_start` (Super Administrator + QA registry account + QA-origin application). Finance verification allocates the locked fee amount; gateway fee stored separately, outside the applicant ledger.
- Server functions (sign-in and scope checked in code, Zod validation): `payment-gateway-admin`, `paypal-create-order`, `paypal-capture-order`, `paypal-reconcile-attempt`, `paypal-simulate`; and `paypal-webhook` (signature-authenticated only; 200 after durable record or known duplicate, 5xx on transient failure, 400 on failed verification).
- Direct PayPal API calls with credentials read server-side from the bound version (deliberate: set-up through the screen with no redeploy). `PayPal-Request-Id` fixed per attempt and step.
- Sandbox host allowed for payers only in non-production; the test checkout path uses the sandbox host under the QA-account/record scope regardless, never for ordinary payers.
- Browser: PayPal button with the public Client ID of the bound version; `PaymentSettings` rewritten; `LicenseePaymentPanel`, `PaymentDetail` and Finance views show order ID, capture ID, fee amount, charge amount, rate, PayPal fee, simulated/test labels.
- Receipt, institution creation and notification keep their existing idempotency keys; tests assert single output under retry.
- Audit entries for set-up, checks, tests, enable/disable, attempts, confirmations and reversals, without secrets.
- No existing payment, receipt, application, role or regulator assignment is changed; AML/CFT freeze and other holds unaffected.

## Not included
- Issuing refunds from OLRAS through PayPal (reversals initiated at PayPal are handled as above).
- PayPal checkout for post-licence services and penalties (their offline route remains).
