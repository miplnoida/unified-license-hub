# Finance menu entry and payment-issue labels

## What you will get

1. A **Finance** section in the staff sidebar with one entry, **Application Payments**, shown to staff who may view fees and payments (Finance Officers, Super Administrators). It opens the existing payments list, so Finance staff no longer have to know that payments sit under "My Payments".
2. In that list and in the payment review window, each payment carries a plain label when something needs attention:
   - **Amount differs from fee due** (paid more or less than the fee)
   - **Partial payment** (paid less than the fee, balance still owed)
   - **Possible duplicate** (another payment for the same application with the same amount or reference)
   - **Failed** (online payment that did not complete)
   - **No proof attached** (offline payment without a supporting document)
   - no label when nothing is wrong
3. A filter on the list: **All / Needs attention / Awaiting verification**.

Nothing changes for applicants: they keep "My Payments" exactly as it is, and they never see the issue labels.

## What stays the same

- Who may verify a payment, the rule that a person cannot verify their own payment, and the regulator limits — all remain decided on the server.
- The labels are information only. They do not block or change a verification; the Finance Officer still decides.
- No existing payment, application or account is changed.
- "My Payments" under My Work stays for applicants and institutions.

## Steps

1. Add the **Finance** sidebar section and the **Application Payments** entry (staff only, requires the view-fees permission), pointing to the existing payments page.
2. Add one shared rule that works out the label(s) for a payment from its amount, the fee due, its status, its proofs and the other payments on the same application.
3. Show the labels as badges in the payments list (staff view only) and at the top of the payment review window, with a one-line explanation (for example "Paid EC$ 30.00 of EC$ 50.00 due").
4. Add the list filter.
5. Check in the running app as a staff account: the sidebar entry appears, the labels match known payments, applicants see no labels.

## Technical details

- Navigation: data change adding a `sec_navigation_items` group (`grp_finance`, audience `internal`) and a link (`nav_finance_application_payments`, `href_override = /payments`, `required_permission_id` = `fee_management.view`). The existing `/payments` route already admits `fee_management` staff via `PAYMENTS_STAFF_MODULES`; no route change. Rollback SQL saved under `.lovable/reviews/payments/`.
- New `src/lib/paymentIssues.ts`: pure function `classifyPaymentIssues(payment, { feeDue, siblings, proofCount })` returning ordered issue codes and a display line; amounts compared in the fee currency. Unit tests in `src/test/paymentIssues.test.ts`, one per label rule plus the clean case.
- `src/pages/payments/PaymentHistory.tsx`: badges and filter rendered only when `isAdmin`; fee due read from the existing application fee data already loaded for the list.
- `src/components/applications/PaymentVerificationDialog.tsx`: issue summary above the decision buttons; decision calls unchanged (`payment_finance_decide`).
- No schema change, no new server rule.

## Not included

- Assigning the Finance Officer role to a person (a Super Administrator does this in Employee Management).
- The approval workflow for Apex Commercial Bank Regulatory Authority (added in Workflow Configuration).
- A signed-in Finance Officer check, until an account holds the role; I will check with the access available and say what could not be confirmed.
