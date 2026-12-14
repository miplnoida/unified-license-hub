# Payment and review page clarity — 2026-12-14

## Scope
Frontend presentation only. No payment, submission, permission, database or backend rule changed.

## Changes
- Replaced the full-width desktop Review & Submit button with a compact action beside a plain-language next-step explanation.
- Kept the existing form-completion, payment, licence, review-dialog and cancellation behaviour unchanged.
- Reduced Pay online and Record offline payment from large to standard buttons; they size to their labels on desktop and stack on mobile.
- Reworded the payment summary using Fee summary, Total fee, Amount left to pay and Payment complete.
- Made payment-detail labels explicit and kept monetary values from shrinking or wrapping.

## Verification
- Isolated browser harness mounted the real `LicenseePaymentPanel` and `ApplicationSubmissionAction` with fixture reads; all backend reads were intercepted and no writes were made.
- Desktop paid state: Review & Submit measured 174.28 × 40 px and its click reached the existing review callback.
- Desktop unpaid state: Pay online measured 132.22 × 40 px; Record offline payment measured 219.80 × 40 px.
- Mobile 390 × 844: actions stacked inside the card, with no horizontal overflow.
- Screenshots: `/tmp/browser/payment-review-ui/screenshots/desktop-paid.png`, `desktop-pending.png`, and `mobile-pending.png`.
- No browser page errors.
- 34 focused application/payment tests passed.
- Not exercised against a genuine signed-in application; no real application or payment record was read for the fixture render or changed.
