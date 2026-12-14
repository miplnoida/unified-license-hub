# Reference / cheque number validation — Record offline payment (2026-12-14)

Path: Applications → Continue Application → Payment step → Pay Offline → Record offline payment.

## Rules (src/lib/offlinePaymentReference.ts) — screen check
No bank reference specification or configured format exists in the project, so these lengths are working defaults.

| Method | Allowed | Length | Message |
|---|---|---|---|
| Bank transfer, Wire transfer | letters, digits, single `-` or `/` between groups; at least 3 digits | 6–35 | Please enter a valid bank transaction reference number. |
| Cheque | digits only, leading zeros kept | 6–10 | Please enter a valid numeric cheque number. |
| Manager's cheque | digits only | 6–12 | Please enter a valid numeric manager's cheque number. |
| Demand draft | digits only | 6–12 | Please enter a valid numeric demand draft number. |
| Cash / over-the-counter | letters, digits, `-` `/`; at least 3 digits; now required | 4–20 | Please enter a valid deposit slip or receipt reference. |

All methods: blank/whitespace, inner spaces, other symbols, emoji, one repeated character (000000, XXXXXX) and filler words (TEST, NA, NONE, NIL, NULL, UNKNOWN, TBC, TBD, SAMPLE, DUMMY) are refused. Checked on typing, paste, leaving the field and payment-method change. Submit payment stays disabled until the reference passes.

Duplicate: the existing server rule (`submit_offline_payment` → `fee_payment_references`, compared ignoring case and punctuation, across all methods and banks) is unchanged; its refusal now shows under the field as "This payment reference has already been submitted. Please verify your payment details." and that reference stays refused until changed.

Unchanged: amount, proof upload, declaration, Finance verification (a declared payment is `pending_verification` until Finance verifies it), application submission. No database or server change.

## Results
- Unit: `offlinePaymentReference.test.ts` 10 passed; `offlinePaymentDialog.test.tsx` 12 passed (existing 10 + duplicate message + field message cases).
- Browser (`/tmp/browser/offline-reference/check.py`, real popup mounted signed out): ASDFGHJKL, @#$%^&, blanks, over-long, emoji, pasted `@@PASTED##` refused for Bank transfer; RB-778812 accepted; switching to Cheque re-checked the entry; ABC123 refused; 000123 accepted with zeros kept; Cash blank refused, DS-004512 accepted; 0 runtime errors.

## Not verified
- Signed-in applicant journey to Finance (Pending verification) and a live duplicate refusal.
- Format rules are not yet enforced by the server; a direct call still gets only the earlier server checks (3+ characters, duplicate, amount).
