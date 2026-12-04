### T04-01-B (F04-01) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Negative / exception
Steps: For Service discovery and draft: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T04-01-C (F04-01) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Integration / persistence
Steps: Execute Service discovery and draft; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Correct published form and fee rules loaded Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T04-02-B (F04-02) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Negative / exception
Steps: For Application submission: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T04-03-B (F04-03) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Negative / exception
Steps: For Scrutiny and correction: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T04-04-C (F04-04) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Integration / persistence
Steps: Execute Assessment and recommendation; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Mandatory gates prevent premature recommendation Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T04-05-A (F04-05) [Partial] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Positive
Steps: Reviewer returns recommendation, authority approves, issue certificate
Expected: Licence and conditions visible in registry and portal
Actual so far: Licence LIC-2026-000168 issued on final approval; visible on licence page, Entity 360 and applicant dashboard with certificate. Licensee portal not verified (no Primary User); no conditions attached.
Gap: DEF-E3-26

### T04-06-A (F04-06) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Positive
Steps: Reject or withdraw with reason and notice
Expected: No licence created; appeal eligibility recorded
Actual so far: None
Gap: None

### T04-06-B (F04-06) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Negative / exception
Steps: For Negative disposition: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T04-06-C (F04-06) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Integration / persistence
Steps: Execute Negative disposition; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: No licence created; appeal eligibility recorded Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T04-07-A (F04-07) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Positive
Steps: Generate assessment and record analyst decision
Expected: Advisory output, evidence and server audit retained
Actual so far: None
Gap: None

### T04-07-B (F04-07) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Negative / exception
Steps: For Licence application AI: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T04-07-C (F04-07) [Not tested] roles: Applicant; licensing officer; supervisor; decision authority
Scenario: Integration / persistence
Steps: Execute Licence application AI; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Advisory output, evidence and server audit retained Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

