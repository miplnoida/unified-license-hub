### T03-01-B (F03-01) [Partial] roles: Applicant; registration officer; registry reviewer
Scenario: Negative / exception
Steps: For New institution registration: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: Signed out, 2 Dec. Browser (/register/applicant): empty step 1 stopped with 'Sector / Sub-sector / Category is required' and a notice; later steps cannot be opened; no registration request sent. Signed-out visitor opening the registration portal, registration status, update form and the staff review list/detail is sent to sign-in. Direct refusals (no record created): empty body, missing fields, terms not accepted, email never verified, email already registered, verification code never issued, code/email missing (400), signed-out approval (401), signed-out read/insert/change of registrations (401). Counts unchanged: 11 registrations, 82 accounts, 4,568 queued notices; no code issued. Not covered: signed-in non-officer or wrong-regulator officer acting on a registration, action in the wrong state (already decided), audit of those refusals - need QA staff sessions. Retry with valid input is evidenced by T03-01-A. Low defect DEF-E4-27.
Gap: DEF-E4-27

### T03-01-C (F03-01) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Integration / persistence
Steps: Execute New institution registration; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Canonical entity and reference created Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T03-02-A (F03-02) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Positive
Steps: Search similar name, identifier and address; resolve match
Expected: No duplicate entity or membership
Actual so far: None
Gap: None

### T03-02-B (F03-02) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Negative / exception
Steps: For Existing entity matching: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T03-02-C (F03-02) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Integration / persistence
Steps: Execute Existing entity matching; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: No duplicate entity or membership Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T03-03-A (F03-03) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Positive
Steps: Submit profile/address change with evidence
Expected: Approved changes update canonical profile with history
Actual so far: None
Gap: None

### T03-03-B (F03-03) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Negative / exception
Steps: For Entity change management: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T03-03-C (F03-03) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Integration / persistence
Steps: Execute Entity change management; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Approved changes update canonical profile with history Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T03-04-A (F03-04) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Positive
Steps: Create person and organisation with typed identity identifiers
Expected: Shared identity reused across cases
Actual so far: None
Gap: None

### T03-04-B (F03-04) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Negative / exception
Steps: For Persons and parties: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T03-04-C (F03-04) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Integration / persistence
Steps: Execute Persons and parties; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Shared identity reused across cases Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T03-05-A (F03-05) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Positive
Steps: Record direct and indirect interests and control; review conflicts
Expected: UBO and group graph reconciles with source
Actual so far: None
Gap: None

### T03-05-B (F03-05) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Negative / exception
Steps: For Ownership and group network: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T03-05-C (F03-05) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Integration / persistence
Steps: Execute Ownership and group network; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: UBO and group graph reconciles with source Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T03-06-B (F03-06) [Not tested] roles: Applicant; registration officer; registry reviewer
Scenario: Negative / exception
Steps: For Entity dossier: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

