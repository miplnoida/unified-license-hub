### T06-01-A (F06-01) [Partial] roles: Primary user; licensing officer; reviewer; finance
Scenario: Positive
Steps: Select eligible licence in renewal window; submit and approve
Expected: Fee, verification and expiry updated with history
Actual so far: Renewal opened by Officer and approved by Approver; expiry moved to 2028-11-30; term #2 in term history. Fee and verification steps not exercised (none configured); licensee-initiated renewal not possible (no Primary User / service).
Gap: DEF-E3-17, DEF-E3-27

### T06-01-B (F06-01) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Negative / exception
Steps: For Renewal: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T06-03-A (F06-03) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Positive
Steps: Submit new controller/director details and F&P
Expected: Approved changes sync canonical registry
Actual so far: None
Gap: None

### T06-03-B (F06-03) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Negative / exception
Steps: For Ownership and key-person change: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T06-03-C (F06-03) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Integration / persistence
Steps: Execute Ownership and key-person change; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Approved changes sync canonical registry Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T06-04-A (F06-04) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Positive
Steps: Request establishment, address or business change
Expected: Approval updates relevant register and obligations
Actual so far: None
Gap: None

### T06-04-B (F06-04) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Negative / exception
Steps: For Branch and business changes: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T06-04-C (F06-04) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Integration / persistence
Steps: Execute Branch and business changes; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Approval updates relevant register and obligations Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T06-05-A (F06-05) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Positive
Steps: Request surrender with outstanding obligations then resolve
Expected: Blocked until conditions met; final status correct
Actual so far: None
Gap: None

### T06-05-B (F06-05) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Negative / exception
Steps: For Surrender and cancellation: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T06-05-C (F06-05) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Integration / persistence
Steps: Execute Surrender and cancellation; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Blocked until conditions met; final status correct Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T06-06-A (F06-06) [Partial] roles: Primary user; licensing officer; reviewer; finance
Scenario: Positive
Steps: Issue notice; receive representations; decide; reinstate
Expected: Lifecycle history and public status correct
Actual so far: Suspension review opened on LIC-2026-000168, notice issued (hand delivery), representation recorded, evidence review concluded, licence suspended; then reinstatement review, verification and reinstatement — licence Active again. One licensing officer performed every step alone (DEF-E3-70). No notice was generated for the institution. Public status while suspended not confirmed (the public licensee list shows no records for the test institution either way).
Gap: DEF-E3-70, DEF-E3-71

### T06-06-B (F06-06) [Partial] roles: Primary user; licensing officer; reviewer; finance
Scenario: Negative / exception
Steps: For Suspension and reinstatement: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: Signed-out caller refused (401). Applicant and analyst are refused, but with a state error raised before the authority check, so the authority check itself is not demonstrated (DEF-E3-74). Licence unchanged.
Gap: DEF-E3-74

### T06-07-A (F06-07) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Positive
Steps: Run expiry process and governed revocation
Expected: Effective date and obligations follow policy
Actual so far: None
Gap: None

### T06-07-B (F06-07) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Negative / exception
Steps: For Expiry and revocation: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T06-07-C (F06-07) [Not tested] roles: Primary user; licensing officer; reviewer; finance
Scenario: Integration / persistence
Steps: Execute Expiry and revocation; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Effective date and obligations follow policy Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T06-08-C (F06-08) [Partial] roles: Primary user; licensing officer; reviewer; finance
Scenario: Integration / persistence
Steps: Execute Appeals; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Decision linked, notification and audit persisted Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: Lodge and acknowledge persisted with audit; no determination, so decision link/outcome not verified. 0 QA emails.
Gap: DEF-E3-33

