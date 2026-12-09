# Applicant payment step: Online / Offline choice and no failure screen

## What was found (checked today)

- The payment step inside the New Application screen shows only one "Pay Now" button. It has no Online / Offline choice. The choice exists only on the application detail page (the "Pay Online" / "Paid Offline" panel).
- "Pay Now" still uses the old simulated payment. Since the PayPal groundwork, the server refuses simulated payment for everyone except registered QA accounts on QA applications, so the step ends in "Payment Failed". The recorded failure at 15:07 UTC for application 1B41149E is "Payment could not be completed for this application."
- Before failing, the button leaves an unfinished online payment row (status "initiated", 50 XCD) on the application. On the next visit the step shows "Payment Pending / Complete Payment", which fails the same way.
- The step treats payment as done only when a completed payment exists. An offline declaration with proof (which the approved rules accept for submission) would not enable "Submit Application" on this screen.
- The final submission check on the server still asks for a completed payment row before it consults the approved eligibility rule (`payment_submission_eligible`), so an accepted offline declaration is turned away at submit.
- Amounts are shown with "$" although the fee is in XCD.
- The same refused "Pay Online" button is on the application detail panel.

Not yet confirmed: whether an online gateway is currently active (expected: none, PayPal sandbox details are still outstanding); whether the unfinished row blocks an offline declaration (the server rule suggests it does not); the source of the "Function components cannot be given refs" console warning seen at 15:05 UTC.

## What will change

1. Payment step (New Application)
   - Replace "Pay Now" with a clear choice: **Pay Online** and **Pay Offline**.
   - Pay Offline opens the existing offline form (bank transfer, wire transfer, cheque, manager's cheque, demand draft, cash), with proof upload required before the declaration is accepted.
   - Pay Online is offered only when the server says online payment is available (configured and tested gateway, or QA simulation for QA accounts on QA applications). Otherwise it is shown as unavailable with a plain explanation, and the applicant is guided to Pay Offline. No failure screen for an unavailable option.
   - After an offline declaration is accepted: show "Payment declared - awaiting Finance verification" with method, reference and amount, and enable "Submit Application".
   - Saved offline details without proof: show "Attach proof to finish" and reopen the form at the proof step.
   - Show amounts in the fee's own currency (XCD), read from the server's fee record.
   - "Payment Failed" stays only for genuine errors, with the server's actual reason.

2. Unfinished online rows
   - The step no longer creates an online payment row unless online payment is actually available.
   - An existing unfinished row from the old button no longer traps the applicant in "Complete Payment"; the Online / Offline choice is shown instead. Existing rows are left untouched (no record is altered or deleted).

3. Final submission
   - The server submission check uses the approved eligibility rule: a gateway-confirmed payment, or an accepted offline declaration with proof covering the full amount. Simulated payments still never satisfy a real fee. Institution creation still needs approval plus Finance verification - unchanged.

4. Application detail panel
   - "Pay Online" follows the same availability rule, so it is never offered when it would be refused.

5. Runtime errors
   - Trace and fix the ref warning if it comes from the payment step or the offline form.

## Not changing

Finance verification, receipts, fee calculation, PayPal settings and checkout wiring, post-licence and penalty payments, AML/CFT freeze, all holds, existing payment records.

## Verification

- Unit tests for the step's decision: which options are offered, and when Submit is enabled (completed payment; accepted offline declaration; saved details without proof; unfinished online row; zero fee).
- Rolled-back database check that the submission rule accepts an offline declaration with proof and refuses one without.
- Signed-in applicant browser run on the payment step needs an approved QA applicant account and QA application; none is available, so the browser journey will be reported as pending, not PASS.

## Technical details

- `src/pages/NewApplication.tsx`: replace `handleProcessPayment` legacy path (`create_or_get_application_payment` then `complete_or_get_application_payment`) with a mode chooser; reuse `OfflinePaymentDialog`; read `payment_gateway_availability` and the fee state (`fetchFeeAssessmentState`, incl. `submission_eligible`) for `paymentComplete`; extend `loadExistingPayment` to recognise `awaiting_proof` / `pending_verification` and ignore legacy `initiated` rows with no gateway attempt. Extract the decision into a small pure helper in `src/lib/` with tests.
- `src/components/applications/LicenseePaymentPanel.tsx`: gate "Pay Online" on the same availability read.
- `supabase/functions/verify-and-submit/index.ts`: replace the "completed row + `application_has_settled_payment`" pair with `payment_submission_eligible` (service role already has execute); redeploy this one function. No schema change expected; if the first step shows the unfinished row does block offline declaration, a small migration with rollback will be proposed separately before applying.
