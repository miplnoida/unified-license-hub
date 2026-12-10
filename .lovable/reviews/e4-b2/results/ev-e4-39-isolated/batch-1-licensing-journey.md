# EV-E4-39 isolated run - Batch 1: licensing journey (9 Dec 2026, 08:55-09:20 UTC)

Environment: draft "QA Certification EV-E4-39", its own test database (not the live one), code at commit `7eae3591f`,
database changes up to `20261028105240` / `0089_paypal_checkout_versions_attempt_binding_events.sql`, all applied.
Browser: Python Playwright, headless Chromium, dev server, 1280x1800. Every positive step was done on screen as the
named persona. API and SQL were used only for read-only confirmation and refusal tests. No email left the system
(dispatch record: email 7 x skipped `qa_suppressed`, 0 sent). No payment gateway, scheduler or publish. AML/CFT untouched.

Personas (all `@qa.olras.invalid`, separate people): applicant A `qa-iso-registrant-a`, applicant B `qa-iso-registrant-b`
(both self-registered on the public pages), reviewer `qa-iso-reviewer` (Licensing Officer), approver `qa-iso-approver`
(Approver/Decision-Maker), Finance `qa-iso-finance`, setup Super Administrator `qa-iso-superadmin`.

Records created by the journey: registrations REG-2026-000001/2, applications APP-2026-000001 (A) and APP-2026-000002 (B, left
as a draft), one payment EC$ 750.00 (XCD) ref BT-2026-120945, invoice INV-2026-000001, licence LIC-2026-000001.

## Setup added in this batch (statements in `setup/`)

| What | How | Why |
|---|---|---|
| "Co-operative Registration Review" workflow | Admin screen (`scripts/s9_regwf.py`) | A new application needs an approved registration |
| Code capture switch for QA addresses | `setup/setup-qa-code-reader.sql` | Registration code is read from the QA capture, never emailed |
| Fee payable = required, fit and proper = not applicable, for the QA regulator | `setup/setup-gates.sql` | No screen exists for this setting (D-ISO-08) |
| Finance account given the Admin level | `setup/setup-finance-admin-level.sql` | A Finance officer holding only "Verify payments" sees no payment (D-ISO-09) |

## Results

| # | Step | Persona | What was done | Observed | After reload / new session | Evidence |
|---|---|---|---|---|---|---|
| 0 | Registration | A, B, reviewer | Public registration with captured code; reviewer approved both | Draft application created for each on approval | Both sign in and see their own draft | `v2_REG-2026-000001_approved`, `v2_REG-2026-000002_approved`, `j2_regA_applications` |
| 1 | Draft isolation | B | Applications list; A's draft by direct address (`/continue`, `/forms`, detail) | A's draft not listed; direct addresses show no data. Refusal tests: read A's application, payment, licence = 0 rows; save into A's draft 403 `APPLICATION_EDIT_FORBIDDEN`; submit A's application 403 `FORBIDDEN` | - | `j3_regB_applications*`, `scripts/j3.py`, `scripts/n1.py` |
| 2 | Form validation | A | Next with nothing; only Year 1; Years 1-2; all three years | Refused until one complete row exists for each of Year 1, 2, 3; then "1 / 1 Completed" | Values and uploaded file restored | `j4_empty_submit`, `j4_only_year1_refused`, `j4_all_years`, `j4_form_completed` |
| 3 | Review declaration | A | Accepted three times in all: (i) first acceptance, (ii) again, (iii) after changing one answer; checked reload, new browser session, re-save without change | **Not reliable (D-ISO-05).** The acceptance was saved only in case (ii): then a new session showed "You have already accepted this declaration on Dec 9, 2026", a re-save without change kept it, and changing an answer asked again (correct). In cases (i) and (iii) the acceptance was not saved: the same tab still showed it accepted, a new session asked again, and after payment the page said "Confirm review first". Exactly one forward button on the Review page in every state | Saved 1 time out of 3 | `j5_decl_*`, `j6_review_after_payment`, `scripts/j5.py` |
| 4 | Offline payment | A | Payment step; Pay Offline; details + proof; double-click Submit payment | Pay Online shown, disabled ("Online payment is not available at the moment"); Submit payment disabled until proof attached; one request, one payment row; dialog closed; "Payment declared - awaiting Finance verification"; amounts EC$ 750.00 (XCD); no page error | Declared state shown, Pay Offline no longer offered | `j5_payment_choice`, `j6_offline_dialog`, `j6_offline_filled`, `j6_declared`, `j6_declared_after_reload` |
| 5 | Submission and lock | A | Submit Application (double-click) | One submission call; APP-2026-000001 "Submitted"; `/continue` and `/forms` return to the read-only page with "under regulator review and can no longer be edited". Refusal tests: second submit `APPLICATION_NOT_EDITABLE`; draft save 403 `APPLICATION_UNDER_REVIEW`; direct change 403 | Status Submitted | `j6_ready_to_submit`, `j6_submitted`, `j7_lock_*`, `scripts/j7.py` |
| 6 | Request for information | reviewer, A | Reviewer raised one question; A answered on the RFI tab; reviewer closed it | Status Information Requested -> Submitted after the answer; answer and closure note shown to both | Yes | `k2_rfi_*`, `k3_applicant_rfi*`, `k4_reviewer_rfi_closed`. See D-ISO-06, D-ISO-07 |
| 6b | Review step | reviewer | Approve step 1 with remarks | Step 1 completed, step 2 with the approver | Yes | `k4_reviewer_after_approve` |
| 8a | Final approval before Finance | approver | Approve step 2 | Refused: "Licensing prerequisites are not satisfied for this application - fees: No verified application payment exists" (422 `LICENSING_READINESS_BLOCKED`); status unchanged; no licence; audit `application_final_approval_blocked` | Status In Progress | `k5_approver_before_finance` |
| 7 | Finance verification | Finance | Payments & Receipts -> Verify -> Verify & issue invoice | Payment Completed, invoice INV-2026-000001; verifier is the Finance person (not reviewer, not approver) | Row shows Completed | `k6_finance_*`. See D-ISO-09 |
| 8b | Final approval | approver | Approve step 2 | Workflow completed, "Final outcome: Approved" | Yes | `k5_approver_final_approved` |
| 9 | Licence | A (new session) | My Licences, Applications | LIC-2026-000001, Active, 9 Dec 2026 - 9 Dec 2027, View and Certificate offered; application shows Approved / Paid | Yes | `k7_applicant_*` |

Audit trail read for APP-2026-000001 (read-only): created, form submitted, submitted, RFI raised / responded / closed, step completed x2,
final approval blocked, final approved, entity provisioned; payment: offline declared, proof uploaded, Finance verified, receipt issued.

## Defects found (not fixed here - to be fixed in the main project)

| ID | Severity | What happens | Steps | Proposed fix |
|---|---|---|---|---|
| D-ISO-05 | High | The accepted declaration is often not saved (2 of 3 acceptances lost). In a new session it is asked again, and after payment the page shows "Confirm review first" instead of Submit Application | 1. Applicant reaches Review, ticks the declaration, Confirm & Proceed. 2. Sign in again in a new browser session and open the application: the declaration is unticked. 3. Record the offline payment: the button reads "Confirm review first" | Likely cause (read from the code, not proven): leaving Review starts two draft saves at once - the step change with the acceptance and the automatic step save without it; each reads the draft and writes it back whole, so the later one can erase the acceptance. Save once, or have the automatic save carry the acceptance; also let a declared payment count as confirmed on the payment page |
| D-ISO-06 | Medium | Raising or closing an RFI answers an error in the background (`not_authorised_to_notify_on_workflow`); no notice to the applicant is queued | Reviewer -> RFI tab -> Raise RFI | Allow the assigned step actor to raise the workflow notice, or send it from the RFI command itself |
| D-ISO-07 | Low | Closing an RFI tries to change the question rows directly and is refused (403 on `application_rfi_items`); the RFI still closes | Reviewer -> Close RFI & resume SLA | Remove the direct change; let the close command mark unanswered items |
| D-ISO-08 | High | No screen to declare whether a fee or fit and proper applies to a licence type. Without it every final approval is blocked ("Configuration required") | New regulator -> application reaches final decision | Add the setting to licence configuration (regulator / sector / category) |
| D-ISO-09 | High | Finance officer holding only "Verify payments" sees an empty Payments & Receipts list and "Application not found" (same as DEF-E3-82) | Sign in as Finance Verification Officer -> Payments | Give payment readers a scoped read (regulator scope + verify/view permission) through a listing command; needs a database and security change with approval |
| D-ISO-10 | Medium | In-app notices "licensee created" and "licence created" fail: required placeholders `licensee_name` / `application_number` are not filled | Final approval -> dispatch record shows 4 failed in-app rows | Pass those values when the events are raised |
| D-ISO-04 | Medium | Review page shows answers by internal names and raw values ("Text Input", "File Upload {"url":...}", "Table Grid [{...}]") | Applicant -> Review step | Use the field labels and the read-only renderer used on Submitted Forms |
| D-ISO-11 | Low | Display: payment status "Pending_verification"; Finance list shows the application as "4411fd39" and applicant "-"; registration detail shows country/state/city as codes; SLA "1d 24h left" for a 48h step, "Total SLA: 1m" | Lists and detail pages above | Label and formatting fixes |
| D-ISO-12 | Low | Applicant B's Applications page shows "Total Requests 0" while B has a draft | B -> Applications | Count drafts or label the tile |

D-ISO-01/02/03 are in `README.md` (Batch 0).

## Case results from this batch

| Test ID | Was | Now | Environment | Basis |
|---|---|---|---|---|
| T04-02-B Application submission - negative | Not tested | PASS | Isolated draft, own test database | Rows 1, 2, 5: incomplete input, wrong person and wrong state all refused on screen and by the server with a clear message; nothing changed; valid retry succeeded; audit present |
| T04-04-C Assessment and recommendation - persistence | Not tested | PASS | Isolated draft, own test database | Rows 6b, 8a, 7, 8b: the gate stopped the premature approval, state survived reload and the next role's sign-in, audit reconciles |

Supporting evidence only (status unchanged): T04-01-C (draft, form and fee persisted; the draft came from registration approval, the applicant did not pick the licence),
T04-05-A (licence issued and visible to the applicant; conditions and licensee portal not exercised), T08-02-A/B/C (one offline payment, one invoice, Finance verified;
needed the D-ISO-09 workaround), T02-01-C (registration with code; persisted), T19 workflow cases, F01-04/05.

Totals after this batch: **87 PASS / 33 Partial / 7 Blocked / 218 Not tested / 24 Frozen** (369). Journeys 0/26 (J04 stays Partial: negative disposition and module links not run).
