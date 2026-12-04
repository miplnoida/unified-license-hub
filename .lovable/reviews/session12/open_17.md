### T17-01-A (F17-01) [Blocked] roles: Applicant; staff; records administrator
Scenario: Positive
Steps: Upload valid/invalid files and run scanner worker
Expected: Pending/error blocked; clean authorized download
Actual so far: Document DOC-2026-000221 uploaded and registered but stays 'Pending scan'; all 23 uploads of the last 30 days are still pending, so no file is ever released (DEF-E3-53). Scheduler activation is outside the approved scope.
Gap: DEF-E3-53

### T17-01-C (F17-01) [Not tested] roles: Applicant; staff; records administrator
Scenario: Integration / persistence
Steps: Execute Upload and scanning; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Pending/error blocked; clean authorized download Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T17-02-A (F17-02) [Not tested] roles: Applicant; staff; records administrator
Scenario: Positive
Steps: Replace document, classify and link to cases
Expected: Previous version and hash retained
Actual so far: None
Gap: None

### T17-02-B (F17-02) [Not tested] roles: Applicant; staff; records administrator
Scenario: Negative / exception
Steps: For Version and metadata: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T17-02-C (F17-02) [Not tested] roles: Applicant; staff; records administrator
Scenario: Integration / persistence
Steps: Execute Version and metadata; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Previous version and hash retained Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T17-03-A (F17-03) [Blocked] roles: Applicant; staff; records administrator
Scenario: Positive
Steps: Search and download as permitted and unauthorized users
Expected: RLS/storage scope enforced, no leakage
Actual so far: No standard staff role holds any document permission; register reachable only by admins.
Gap: DEF-E3-45

### T17-03-C (F17-03) [Not tested] roles: Applicant; staff; records administrator
Scenario: Integration / persistence
Steps: Execute Scope and search; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: RLS/storage scope enforced, no leakage Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T17-04-A (F17-04) [Not tested] roles: Applicant; staff; records administrator
Scenario: Positive
Steps: Apply policy, hold and approved disposal
Expected: Evidence preserved when hold active
Actual so far: None
Gap: None

### T17-04-B (F17-04) [Not tested] roles: Applicant; staff; records administrator
Scenario: Negative / exception
Steps: For Retention and legal hold: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T17-04-C (F17-04) [Not tested] roles: Applicant; staff; records administrator
Scenario: Integration / persistence
Steps: Execute Retention and legal hold; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Evidence preserved when hold active Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T17-05-A (F17-05) [Not tested] roles: Applicant; staff; records administrator
Scenario: Positive
Steps: Simulate storage/scanner outage and retry
Expected: No lost files or false clean status
Actual so far: None
Gap: None

### T17-05-B (F17-05) [Not tested] roles: Applicant; staff; records administrator
Scenario: Negative / exception
Steps: For Provider resilience: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T17-05-C (F17-05) [Not tested] roles: Applicant; staff; records administrator
Scenario: Integration / persistence
Steps: Execute Provider resilience; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: No lost files or false clean status Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

