# Remember the review confirmation and unblock submission after payment

## What is wrong today (confirmed in the code)

- The applicant's review confirmation is remembered only in the browser tab's temporary storage (`sessionStorage`), not with the application. A new tab, a new sign-in or a cleared session forgets it.
- The payment step's final button is disabled with "Confirm review first" whenever that temporary flag is missing, even when the payment has already been declared. This is the blocked screen in the screenshot (application 1B41149E).
- The Review page asks for the declaration again on every visit for the same reason, and only shows "Continue to Payment" when the temporary flag is present.
- The application draft already records `wizard_step` and `completed_steps` (which includes `review` once the applicant moves on to payment), so the information needed to remember the confirmation is already saved with the draft.

## What will change

1. Save the review confirmation with the application
   - When the applicant ticks the declaration and continues, store a confirmation time in the application's saved draft data alongside the existing step progress.
   - On opening the application, restore the confirmation from the saved draft. Treat it as already confirmed when any of these is true: the saved confirmation time exists, the saved completed steps include `review`, or a payment has already been declared/recorded for the application (payment can only be reached after review).
   - Keep the temporary tab flag only as a fast fallback.

2. Payment step
   - Once payment is declared or completed and review is already confirmed, the final button reads "Submit Application" and is enabled.
   - "Confirm review first" appears only when review has genuinely never been confirmed, and it becomes a working button that takes the applicant to Review instead of a dead, disabled one.

3. Review page
   - If the declaration was already accepted, show it as accepted (ticked, read-only, with the confirmation date) instead of asking again, and show the forward button straight away.
   - The forward button reads "Continue to Payment" when payment is still outstanding, and "Continue to Submit" when payment is already declared or completed.
   - The step indicator at the top lets the applicant move between Review and Payment freely once review is confirmed.

4. Safety rule kept
   - If the applicant goes back and changes any form answer after confirming, the confirmation is cleared and the declaration is asked once more, so the declaration always covers what is actually submitted.

## Not changing

- Payment rules, Finance verification, offline payment records and the server submission checks stay exactly as they are.
- The existing record for application 1B41149E is not edited; it will be recognised as reviewed because its payment was already declared.
- No database structure changes.

## Technical details

- `src/pages/NewApplication.tsx`: replace the sessionStorage-only `reviewConfirmed` with a value hydrated from `applications.data` (`review_confirmed_at`, `completed_steps`) plus the payment-state signal (`paymentStepDecision.canSubmit`, `hasSuccessfulPaymentRecord`, `paymentStatus === 'success'`); write `review_confirmed_at` through the existing draft save in `markReviewConfirmed` / `handleProceedToPayment`; clear it in the form-answer save path when it is set.
- Enable `useApplicationPaymentStep` on the review step too, so the Review page knows whether payment is already declared.
- `ApplicationReviewBuilder` (and its acknowledgement child): accept an `acknowledged` / `acknowledgedAt` prop to render the accepted, read-only state.
- Small pure helper (e.g. in `src/lib/applicationPaymentStep.ts`) deciding "review confirmed" and the forward-button label, with unit tests: confirmed from saved time; confirmed from completed steps; confirmed from declared payment; not confirmed for a fresh draft; cleared after an answer edit.
- Verification: unit tests plus the build check; a signed-in applicant browser check on 1B41149E remains for you, as no approved QA applicant account is available.
