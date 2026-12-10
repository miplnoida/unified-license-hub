# EV-E4-39 isolated run - review declaration fix, T04-04-C and T08-02-B rechecks

Environment: draft "QA Certification EV-E4-39", its own test database (2 applications, no real users). Date 9 Dec 2026, 09:40-09:55 UTC. Browser: Python Playwright, headless Chromium, 1280x1800, dev server. Persona: QA applicant B (application APP-2026-000002) unless stated. No email left the system. Scripts: `scripts/p0.py`, `p1.py`, `p2.py`, `n4.py`, `n5.py`. Screenshots: `screenshots/p1_*`, `p2_*`, `n5_*`.

## 1. Review declaration (D-ISO-05)

### Cause - confirmed before any code change

Leaving Review starts two draft saves 10 ms apart: (1) the step change, carrying the acceptance; (2) the automatic step save, which had read the whole draft a moment earlier and writes that whole copy back. The server keeps fields a save does not mention, so save 2 is harmless on a first acceptance (the fields are not in its copy yet). Once an answer change has stored "declaration required again", save 2 carries that older value explicitly and overwrites the fresh acceptance.

Recorded in the browser, before the fix, after changing one answer - 3 runs, lost 3 of 3:

```
save#5 SENT step=payment review_confirmed_at=2026-12-09T09:43:36.514Z reconfirm=False   <- acceptance
save#6 SENT step=payment review_confirmed_at=None reconfirm=True                        <- automatic save, older copy
save#5 DONE 200 / save#6 DONE 200
stored: review_confirmed_at=NULL reconfirm=true                                          <- acceptance overwritten
```

The first-ever acceptance in Batch 1 that did not save is consistent with the page being left about 150 ms after the click, before the save was sent (the page reads fees and payment state first); it could not be reproduced here (first acceptance: saved).

### Fix (in this draft only; to be carried to the main project)

Commit `674e23d84`.
- `src/lib/applicationPaymentStep.ts`: new `wizardStepSave` - a step change sends only the step fields, plus the declaration only when the caller hands it over.
- `src/pages/NewApplication.tsx` `persistWizardStep`: no longer reads the draft and writes it back whole; sends `wizardStepSave(...)`.
- `src/pages/PostLicenseApplicationForms.tsx` `persistFormsData`: sends only the changed form's answers (and the "required again" fields when an answer changed) instead of its in-memory copy of the whole request.
- `src/lib/applicationPaymentStep.test.ts`: 3 new rules (22 tests pass): automatic step save carries no declaration; accepting step change carries it; a recorded payment does not replace a declaration cleared by a changed answer.

### Verification after the fix (browser, applicant B)

| Check | Result |
|---|---|
| Accept, go to payment, return to Review - 5 rounds, page reloaded each round | Remembered 5 of 5; "You have already accepted this declaration on Dec 9, 2026"; stored time unchanged |
| Change one answer, then Review - 3 rounds | Asked again each time (box unticked, "Confirm & Proceed"); after accepting, saved 3 of 3 (was 0 of 3) |
| Fresh sign-in (new browser session) before payment | Remembered |
| Offline payment EC$ 750.00 (XCD), ref BT-2026-120951 | Submit disabled without proof; one payment row on double-click; dialog closed; "Payment declared - awaiting Finance verification"; Submit Application enabled |
| After payment: reload, then fresh sign-in | Remembered; forward button reads "Continue to Submit" |
| After payment: change one answer | Declaration required again - also in a fresh sign-in (payment does not stand in for it) |
| Re-accept after payment, fresh sign-in, payment page | Remembered; Submit Application enabled; still exactly one payment |
| Forward buttons on Review | Exactly one in every state |
| Page errors | None |

Not verified: post-licence forms in the browser. The same fix is applied there, but this draft has no licence holder who may file post-licence requests and no post-licence form for the QA sector yet (see batch notes). Status of the declaration defect: fixed and verified here for new applications; post-licence verification pending.

## 2. T04-04-C Assessment and recommendation - persistence: PASS -> Partial

Criteria: "Mandatory gates prevent premature recommendation. Persisted record, scope, audit and related data reconcile; **no manual DB intervention**", signed in as the next authorised role.

Met in Batch 1: gate refused the premature final approval; state survived reload and each next role's sign-in; audit reconciles.
Not met: the run needed two direct database statements - the fee / fit-and-proper declaration (`setup/setup-gates.sql`, no screen exists, D-ISO-08) and Admin level for the Finance account so it could see the payment (`setup/setup-finance-admin-level.sql`, D-ISO-09). With normal roles only, a Finance officer holding "Verify payments" cannot see the payment and final approval cannot be reached. Also not covered: checklist and risk checks as separate recorded steps.
Status corrected to **Partial** (isolated draft, own test database). Waits on proposed changes P3 and P4.

## 3. T08-02-B Payment receipt - negative: stays PASS, receipt evidence added

Criteria: "Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required."

Refusal tests on receipt RCT-2026-000001 / invoice INV-2026-000001 (application A, EC$ 750.00 XCD) and on B's unverified payment (`scripts/n4.py`):

| Caller | Read A's receipt | Issue receipt for unverified payment | Change amount / void / insert / delete receipt |
|---|---|---|---|
| Signed out | 401 | 401 | 401 |
| Other applicant (B) | 0 rows | own payment: 400 "A receipt can only be issued for a settled payment"; A's: 403 "You do not have access to this payment" | 403 |
| Payer (A) | own receipt | B's: 403 | 403 |
| Reviewer, approver | readable (staff on the case) | 403 "Issuing a receipt requires finance authority" | 403 |
| Finance | - | 400 not settled; invoice "available once the payment is confirmed"; unknown payment 403 | 403 |

Repeat issue for the verified payment returns the same receipt (`issued: false`) - no second receipt. Receipts before and after: 1, unchanged. Audit holds one `payment.receipt.issued`, one `invoice_issued`, one `payment_finance_verified`.
In the browser (`scripts/n5.py`): B's unverified payment shows "Receipt # -" and no receipt or invoice action; B opening A's payment by URL gets "Payment not found"; A sees RCT-2026-000001 on a Completed payment.
Observation (not a criterion failure): refused attempts on receipts are not written to the audit trail; issuance is.
