### T02-01-C (F02-01) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Integration / persistence
Steps: Execute Account registration and OTP; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Verified identity logs in; expired token rejected Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T02-02-A (F02-02) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Positive
Steps: Upload authorization letter and request access to existing institution
Expected: Reviewer approves scoped membership without duplication
Actual so far: None
Gap: None

### T02-02-B (F02-02) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Negative / exception
Steps: For Entity access request: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T02-02-C (F02-02) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Integration / persistence
Steps: Execute Entity access request; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Reviewer approves scoped membership without duplication Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T02-03-A (F02-03) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Positive
Steps: Request transfer, approve and provision successor
Expected: Old authority revoked and new authority audited
Actual so far: None
Gap: None

### T02-03-B (F02-03) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Negative / exception
Steps: For Primary user handover: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T02-03-C (F02-03) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Integration / persistence
Steps: Execute Primary user handover; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Old authority revoked and new authority audited Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T02-04-A (F02-04) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Positive
Steps: Invite preparer and signatory; approve and revoke access
Expected: Only granted capabilities work
Actual so far: None
Gap: None

### T02-04-B (F02-04) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Negative / exception
Steps: For Secondary users: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T02-04-C (F02-04) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Integration / persistence
Steps: Execute Secondary users; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Only granted capabilities work Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T02-05-C (F02-05) [Partial] roles: Applicant; primary user; security administrator; reviewer
Scenario: Integration / persistence
Steps: Execute Staff roles and scope; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Role and scope enforced in UI and API Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: QA administrator created role 'QA-E4 Application Review Clerk' in the role editor, reopened it and saved one change; reopened again: grants exactly as saved; canonical record and legacy mirror both hold 7 permissions; two activity-log entries (8 then 7 permissions). Not done: sign-in as the next role and scope enforcement for a user holding the role (no role change allowed on QA accounts).
Gap: DEF-E4-18 (fixed)

### T02-06-B (F02-06) [Partial] roles: Applicant; primary user; security administrator; reviewer
Scenario: Negative / exception
Steps: For Session and recovery: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: Restated 2 Dec against the original criteria: signed-out protected pages, wrong/empty credentials, reset page without link, no-session/forged-session refusals verified; wrong-state/expired code, lockout, audit of refusals and other roles not covered.
Gap: None

### T02-06-C (F02-06) [Not tested] roles: Applicant; primary user; security administrator; reviewer
Scenario: Integration / persistence
Steps: Execute Session and recovery; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Former user cannot use protected services Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

