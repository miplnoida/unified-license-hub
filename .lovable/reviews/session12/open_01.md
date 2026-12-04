### T01-01-B (F01-01) [Not tested] roles: Configuration maker; approver
Scenario: Negative / exception
Steps: For Sectors, subsectors, categories and regulators: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T01-02-A (F01-02) [Not tested] roles: Configuration maker; approver
Scenario: Positive
Steps: Configure sector-specific licence type and service applicability
Expected: Only eligible services offered
Actual so far: None
Gap: None

### T01-02-B (F01-02) [Not tested] roles: Configuration maker; approver
Scenario: Negative / exception
Steps: For Licence types and eligibility: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T01-02-C (F01-02) [Not tested] roles: Configuration maker; approver
Scenario: Integration / persistence
Steps: Execute Licence types and eligibility; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Only eligible services offered Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T01-03-B (F01-03) [Not tested] roles: Configuration maker; approver
Scenario: Negative / exception
Steps: For Form studio: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T01-04-A (F01-04) [Not tested] roles: Configuration maker; approver
Scenario: Positive
Steps: Draft, simulate, approve, activate and retire effective-dated policy
Expected: Runtime uses approved version and preserves history
Actual so far: None
Gap: None

### T01-04-B (F01-04) [Not tested] roles: Configuration maker; approver
Scenario: Negative / exception
Steps: For Policy governance: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T01-04-C (F01-04) [Not tested] roles: Configuration maker; approver
Scenario: Integration / persistence
Steps: Execute Policy governance; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Runtime uses approved version and preserves history Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T01-05-A (F01-05) [Not tested] roles: Configuration maker; approver
Scenario: Positive
Steps: Define stages, roles, branching, SLA and escalation; activate
Expected: Case follows published template and records version
Actual so far: None
Gap: None

### T01-05-B (F01-05) [Not tested] roles: Configuration maker; approver
Scenario: Negative / exception
Steps: For Workflow configuration: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T01-05-C (F01-05) [Not tested] roles: Configuration maker; approver
Scenario: Integration / persistence
Steps: Execute Workflow configuration; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Case follows published template and records version Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T01-06-A (F01-06) [Not tested] roles: Configuration maker; approver
Scenario: Positive
Steps: Configure currency, fee, holidays, due dates and effective dates
Expected: Calculations and deadlines match approved configuration
Actual so far: None
Gap: None

### T01-06-B (F01-06) [Not tested] roles: Configuration maker; approver
Scenario: Negative / exception
Steps: For Fee and calendar configuration: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T01-06-C (F01-06) [Not tested] roles: Configuration maker; approver
Scenario: Integration / persistence
Steps: Execute Fee and calendar configuration; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Calculations and deadlines match approved configuration Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

