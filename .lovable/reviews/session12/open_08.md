### T08-01-A (F08-01) [Partial] roles: Applicant; finance maker; reviewer
Scenario: Positive
Steps: Apply schedule to new, renewal and variation transactions
Expected: Amount, currency and effective version correct
Actual so far: The new-application fee (EC$ 10.00, Application Fee) assessed on 30 Nov is shown to the applicant with its breakdown. Renewal and variation fees, currency rules and schedule version not verified.
Gap: None

### T08-01-B (F08-01) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Negative / exception
Steps: For Fee assessment: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T08-01-C (F08-01) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Integration / persistence
Steps: Execute Fee assessment; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Amount, currency and effective version correct Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T08-02-A (F08-02) [Partial] roles: Applicant; finance maker; reviewer
Scenario: Positive
Steps: Record or simulate authorized payment and receipt
Expected: Idempotent payment linked to invoice and case
Actual so far: Applicant sees the completed simulated payment (TXN-1796047347-3DD82F) with fee breakdown; invoice INV-2026-000027 downloads as a PDF carrying receipt RCT-2026-000120, amount, method and reference. No separate receipt download is offered; staff payment verification not exercised because QA staff see no payments (DEF-E3-82). No new payment made this round.
Gap: DEF-E3-82

### T08-02-B (F08-02) [Partial] roles: Applicant; finance maker; reviewer
Scenario: Negative / exception
Steps: For Payment receipt: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: Payment records: signed-out caller refused (401); analyst, officer and approver read 0 rows; applicant reads only their own. Read checks only; no change attempted.
Gap: None

### T08-02-C (F08-02) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Integration / persistence
Steps: Execute Payment receipt; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Idempotent payment linked to invoice and case Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T08-03-A (F08-03) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Positive
Steps: Match payment to bank/provider reference; approve
Expected: No duplicate credit; unmatched items flagged
Actual so far: None
Gap: None

### T08-03-B (F08-03) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Negative / exception
Steps: For Reconciliation: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T08-03-C (F08-03) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Integration / persistence
Steps: Execute Reconciliation; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: No duplicate credit; unmatched items flagged Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T08-04-A (F08-04) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Positive
Steps: Request waiver/refund and approve with reason
Expected: Ledger and gate update correctly
Actual so far: None
Gap: None

### T08-04-B (F08-04) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Negative / exception
Steps: For Waiver and refund: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T08-04-C (F08-04) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Integration / persistence
Steps: Execute Waiver and refund; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Ledger and gate update correctly Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T08-05-A (F08-05) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Positive
Steps: Age overdue fees and reconcile conversion rate
Expected: Entity balance and base reporting accurate
Actual so far: None
Gap: None

### T08-05-B (F08-05) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Negative / exception
Steps: For Arrears and multi-currency: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T08-05-C (F08-05) [Not tested] roles: Applicant; finance maker; reviewer
Scenario: Integration / persistence
Steps: Execute Arrears and multi-currency; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Entity balance and base reporting accurate Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

