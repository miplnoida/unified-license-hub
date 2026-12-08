# Offline payment: one submission, window closes, no repeated entry

## What was found (checked today)

- Your test at 15:20 UTC on application 1B41149E saved the offline details (bank transfer, reference 123456789, 50 XCD) with status "awaiting proof" and no proof attached. Nothing was sent to Finance.
- The window is built as two steps: "Submit for verification" only saves the details, then the same window asks for proof and a second "Submit declaration". The success message after step one makes it look finished while the window stays open.
- A fault from my last change makes it worse: after step one the payment step refreshes and the window is rebuilt, so it shows the empty details form again. Entering the same details again is accepted as "resumed", which is the repeated entry you saw.
- A console warning ("Function components cannot be given refs") is raised from this window at the moment the proof step appears.
- The server already refuses a second offline payment once one is awaiting Finance, and refuses a reused reference; the screen simply never reaches that point cleanly.

## What will change

1. One form, one submission
   - The "Record offline payment" window becomes a single form: method, amount, date, bank, reference, remarks and the proof of payment file(s) chosen in the same form (PDF, JPG, PNG, DOC; 10 MB each).
   - One button, "Submit payment". It is disabled until the required fields and at least one proof file are present, and while a submission is running, so a double click cannot submit twice.
   - On submit the details are saved, the proof is uploaded and the declaration is sent to Finance in one go.

2. On success
   - The window closes, a single success message is shown, and the payment step changes to "Payment declared - awaiting Finance verification".
   - The page moves you straight to the next action, "Submit Application" (payment is the last step of the application, so this is the next step), which is now enabled.
   - The Online / Offline choice is no longer shown for that application, so the same payment cannot be entered again.

3. On error
   - The window stays open with your entries kept, and the server's actual reason is shown inside the window (for example: reference already used, amount above the balance, bank name missing, a payment already awaiting verification, file too large or wrong type).
   - If details were saved but the proof upload failed, the step shows "Attach proof to finish"; reopening goes directly to attaching proof for that saved payment - the details are not asked for again.

4. No repeated entry
   - The window is kept in one place on the page so a refresh of the payment step can no longer rebuild it and blank the form.
   - If an offline payment for the application is already saved or awaiting Finance, the details form is never offered again.
   - Your existing saved payment (reference 123456789, awaiting proof) is kept as it is; the step will ask only for its proof.

5. Console warning
   - Remove the cause of the ref warning in this window and confirm it no longer appears.

The same window is used on the application detail page ("Paid Offline"), so it gets the same behaviour.

## Not changing

Server payment rules, Finance verification, receipts, fees, online payment, existing payment records, all holds.

## Verification at my end

- Automated screen tests that drive the real window in a test browser environment with the server calls stood in:
  - success: one submission -> window closed, declared status shown, Submit Application enabled, no second form;
  - each server refusal -> message shown in the window, entries kept, window open;
  - double click -> one submission only;
  - proof upload failure -> reopen goes to proof only;
  - no console warnings or errors during the flow.
- Read-only check of the live record after your next test (status, proof count, declared time).
- A signed-in applicant run in the real browser by me still needs a QA applicant account, which does not exist and which I may not create or replace under the standing rules; I will not use your account. I will report this part as not run rather than as passed.

## Technical details

- `src/components/payments/OfflinePaymentDialog.tsx`: single-form flow; staged files in local state; sequence `submit_offline_payment` -> upload to `payment-documents` + `payment_attachments` insert -> `offline_payment_declare`; inline error area; `resumePaymentId` mode shows proof-only; new `onDeclared` callback. Stop rendering `PaymentAttachments` for the new-payment path.
- `src/components/applications/ApplicationPaymentStep.tsx`: render the dialog once at a fixed position outside the view branches; refresh only after the dialog closes; `onDeclared` -> parent.
- `src/pages/NewApplication.tsx`: on declared, refetch payment summary and scroll/focus the "Submit Application" button.
- `src/components/applications/LicenseePaymentPanel.tsx`: use the same success callback.
- Tests: `src/test/offlinePaymentDialog.test.tsx`, `src/test/applicationPaymentStep.test.tsx` (mocked `supabase`, `console.error` spy).
