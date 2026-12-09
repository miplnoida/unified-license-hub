# Review and Payment pages: remove the duplicate button and the wrong "pending" message

## What I confirmed on application 1B41149E

- The Review page shows the forward button twice: once inside the Review & Declaration card and once in the bar under it, next to "Back to Documents". Both do the same thing.
- The application has three payment records:
  1. 15:07 – an unfinished record left by the retired "Pay Now" button (never paid).
  2. 15:20 – the first offline entry, withdrawn (cancelled).
  3. 15:32 – the offline payment with proof, declared and waiting for Finance.
- The message "Payment is already pending for this application" is triggered by record 1, the dead "Pay Now" record, not by the real payment. The Continue button still uses an old check that reads raw payment records, while the rest of the page already uses the server's payment summary. That is the logical error: two different sources deciding the same thing.
- The same old check also drives the page's subtitle, which says "Review the receipt details" although an offline declaration has no receipt yet.

## Changes

1. Review page
   - Remove the forward button from the bottom bar. Only "Back to Documents" stays there; the single forward button remains inside the Review & Declaration card.

2. Continue to Submit / Continue to Payment
   - Remove both pop-up messages ("Payment is already pending…" and "Payment already completed…"). The page the applicant lands on already states the payment status, so no pop-up is needed.
   - Stop using the old raw-record check to decide "pending". An unfinished record from the retired button is ignored everywhere on this page.

3. Payment page once payment is made or declared
   - Title becomes "Submit Application" instead of "Application Payment".
   - Subtitle matches the real state:
     - declared offline: "Your payment has been declared and is awaiting Finance verification. You can submit your application now."
     - paid: "Payment has been received. You can submit your application now."
   - The fee summary and the payment status panel stay as a read-only record; no payment choice is offered again.
   - "Submit Application" stays the only action, with "Back to Review" on the left.
   - When nothing has been paid yet the page is unchanged: "Application Payment" with Pay Online / Pay Offline.

4. Post-licence requests
   - Check the same two points (duplicate forward button, pop-up from old records) and apply the same correction where present.

## Not changed

- No payment record is edited or deleted; the unfinished and withdrawn records on 1B41149E stay as history.
- Server rules for submission, Finance verification and the declaration-once rule are untouched.
- No database change.

## Technical details

- `src/pages/NewApplication.tsx`
  - Review step footer: delete the `reviewConfirmed && <Button … handleProceedToPayment>` block (around line 2509).
  - `handleProceedToPayment`: drop the two `toast.info` calls; keep `hydratePaymentState` only for the settled-payment receipt display.
  - Payment card header: derive title/description from `paymentStepDecision.view` and `paymentMade` instead of `paymentComplete` alone.
- `src/lib/applicationPaymentStep.ts`: add a small pure helper returning the payment page heading and subtitle from the server decision; unit tests for choose, proof required, awaiting Finance, paid, and "stale unfinished record with a declared payment".
- `src/pages/PostLicenseApplicationForms.tsx`: same review only if the duplicate or pop-up exists there.

## Verification

- Unit tests for the new helper and a render test that the Review page shows exactly one forward button.
- Build check.
- Signed-in applicant check in the browser is still not possible without an approved test applicant account, so it will be reported as pending for you to confirm on 1B41149E.
