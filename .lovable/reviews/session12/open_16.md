### T16-02-A (F16-02) [Not tested] roles: Officer; entity user; communications admin
Scenario: Positive
Steps: Issue case request, entity responds and officer closes
Expected: Linked thread and confidential notes isolated
Actual so far: None
Gap: None

### T16-02-B (F16-02) [Not tested] roles: Officer; entity user; communications admin
Scenario: Negative / exception
Steps: For RFI thread: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T16-02-C (F16-02) [Not tested] roles: Officer; entity user; communications admin
Scenario: Integration / persistence
Steps: Execute RFI thread; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Linked thread and confidential notes isolated Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T16-03-A (F16-03) [Not tested] roles: Officer; entity user; communications admin
Scenario: Positive
Steps: Approve template and generate official notice
Expected: Correct version, branding and recipient
Actual so far: None
Gap: None

### T16-03-B (F16-03) [Not tested] roles: Officer; entity user; communications admin
Scenario: Negative / exception
Steps: For Templates and letters: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T16-03-C (F16-03) [Not tested] roles: Officer; entity user; communications admin
Scenario: Integration / persistence
Steps: Execute Templates and letters; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Correct version, branding and recipient Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T16-04-A (F16-04) [Not tested] roles: Officer; entity user; communications admin
Scenario: Positive
Steps: Send to test mailbox and receive provider event
Expected: Sent/delivered/bounced evidence and retry
Actual so far: None
Gap: None

### T16-04-B (F16-04) [Not tested] roles: Officer; entity user; communications admin
Scenario: Negative / exception
Steps: For Delivery and bounce: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T16-04-C (F16-04) [Not tested] roles: Officer; entity user; communications admin
Scenario: Integration / persistence
Steps: Execute Delivery and bounce; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Sent/delivered/bounced evidence and retry Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T16-05-A (F16-05) [Not tested] roles: Officer; entity user; communications admin
Scenario: Positive
Steps: Advance time and run scheduled sweep
Expected: Warning, breach, owner and queue align
Actual so far: None
Gap: None

### T16-05-B (F16-05) [Not tested] roles: Officer; entity user; communications admin
Scenario: Negative / exception
Steps: For SLA and escalation: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T16-05-C (F16-05) [Not tested] roles: Officer; entity user; communications admin
Scenario: Integration / persistence
Steps: Execute SLA and escalation; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Warning, breach, owner and queue align Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T16-06-C (F16-06) [Not tested] roles: Officer; entity user; communications admin
Scenario: Integration / persistence
Steps: Execute Preferences and notification health; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: No silent delivery failures; health visible Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

