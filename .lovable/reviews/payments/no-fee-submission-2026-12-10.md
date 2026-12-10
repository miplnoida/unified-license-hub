# No-fee application could not be submitted (2026-12-10)

- Report: APP-2026-002041 (`da898a37-78fc-462a-95de-ed5793b19f2e`), payment step says "No payment required", Submit refused with PAYMENT_NOT_ELIGIBLE.
- Cause: `payment_submission_eligible` (0087) accepted only a settled payment or an offline declaration with proof. The fee engine resolves no fee for this category (`basis NO_FEE_RESOLVED`), there is no fee record and no payment, so the rule returned false. The page decided "no fee" in the browser; the server had no such case.
- Fix: migration `0095_no_fee_application_submission` adds server-only `payment_nothing_payable` and ORs it into `payment_submission_eligible` (used by `verify-and-submit`, `submit_application`, `payment_state`). Rollback: `rollback-0095.sql`.
- Read-back: `payment_nothing_payable` = true and `payment_submission_eligible` = true for the application; `scripts/verify-no-fee-submission.sql` checks 1-4 passed (14 unpaid fee-bearing applications stay ineligible; positive fee records, renewals and post-licence requests never count as free; not callable from the browser).
- Not done: no signed-in browser submission; the application was not submitted on the applicant's behalf.
- Owner decision 2026-12-10 ("Yes, skip Finance"): migration `0096_no_fee_application_skips_finance_verification` lets `payment_finance_verified_in_full` hold when nothing is payable and no non-cancelled payment is on record. Rollback `rollback-0096.sql`. Verify script check 5 passed. No approval was performed to test it.
