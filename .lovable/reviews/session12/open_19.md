### T19-01-A (F19-01) [Partial] roles: Officer; supervisor; administrator; auditor
Scenario: Positive
Steps: Create cases across modules; claim, delegate and reassign
Expected: One canonical task with owner and due date
Actual so far: Officer's My Work lists the open information request as one item with its institution. Counts shown for other scopes (278 all work, 52 awaiting my approval) look wider than the officer's remit (DEF-E3-68, to confirm). The item remains after its examination closed (DEF-E3-69).
Gap: DEF-E3-68, DEF-E3-69

### T19-01-B (F19-01) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Negative / exception
Steps: For My Work and assignment: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T19-01-C (F19-01) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Integration / persistence
Steps: Execute My Work and assignment; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: One canonical task with owner and due date Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T19-03-A (F19-03) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Positive
Steps: Disable module; test routes, API and scheduled jobs
Expected: All operations fail closed consistently
Actual so far: None
Gap: None

### T19-03-C (F19-03) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Integration / persistence
Steps: Execute Package entitlement; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: All operations fail closed consistently Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T19-05-A (F19-05) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Positive
Steps: Replay failed provider or provisioning job
Expected: Idempotent result, dead-letter and recovery evidence
Actual so far: None
Gap: None

### T19-05-B (F19-05) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Negative / exception
Steps: For Integration and retry: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T19-05-C (F19-05) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Integration / persistence
Steps: Execute Integration and retry; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Idempotent result, dead-letter and recovery evidence Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T19-06-A (F19-06) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Positive
Steps: Restore isolated environment and validate key cases
Expected: Approved RPO/RTO demonstrated
Actual so far: None
Gap: None

### T19-06-B (F19-06) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Negative / exception
Steps: For Backup and recovery: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T19-06-C (F19-06) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Integration / persistence
Steps: Execute Backup and recovery; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Approved RPO/RTO demonstrated Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T19-07-A (F19-07) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Positive
Steps: Run agreed load and keyboard/browser checks
Expected: Meets approved targets with no critical accessibility defect
Actual so far: None
Gap: None

### T19-07-B (F19-07) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Negative / exception
Steps: For Performance and accessibility: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T19-07-C (F19-07) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Integration / persistence
Steps: Execute Performance and accessibility; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Meets approved targets with no critical accessibility defect Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T19-08-A (F19-08) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Positive
Steps: Reconcile migrated records and publish release
Expected: Counts, identifiers, permissions and rollback verified
Actual so far: None
Gap: None

### T19-08-B (F19-08) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Negative / exception
Steps: For Migration and cutover: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T19-08-C (F19-08) [Not tested] roles: Officer; supervisor; administrator; auditor
Scenario: Integration / persistence
Steps: Execute Migration and cutover; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Counts, identifiers, permissions and rollback verified Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

