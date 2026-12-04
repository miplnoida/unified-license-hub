### T07-03-A (F07-03) [Partial] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Positive
Steps: Submit organization access and approve user provisioning
Expected: Correct membership and retry behavior
Actual so far: First Primary User of the QA institution created through the institution's Web Users screen by an authorised administrator: approved membership as Primary Representative and primary portal access, sign-in and forced password change completed (EV-E4-23). Primary User then submitted an add-user access request with an authorisation letter and withdrew it (EV-E4-26). Not done: staff review and approval of an access request and the resulting provisioning (needs staff sessions; Primary User replacement stays on hold).
Gap: DEF-E3-80, DEF-E3-51

### T07-03-B (F07-03) [Partial] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Negative / exception
Steps: For Membership and access letter: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: Screen refuses a request without letter, reason, role or name/email. Server refuses, for the Primary User: empty letter, letter path outside the institution's folder, unknown request type (400); review and decide (403); second withdrawal (403); another institution's profile (403). Staff decision page is 'Access Denied' to the institution user. No unauthorised change. Not done: ended/expired/future-dated access refusal (held, S16).
Gap: None

### T07-03-C (F07-03) [Partial] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Integration / persistence
Steps: Execute Membership and access letter; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Correct membership and retry behavior Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: Request UAR-2026-7254A7BA persisted after reload with its letter; withdrawal persisted after reload; SUBMITTED and WITHDRAWN events recorded with the actor. Not done: sign-in as the reviewing officer and reconciliation on the staff queue (needs staff session).
Gap: None

### T07-04-A (F07-04) [Not tested] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Positive
Steps: Preparer drafts and signatory submits
Expected: Separation of authority enforced
Actual so far: None
Gap: None

### T07-04-B (F07-04) [Not tested] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Negative / exception
Steps: For Delegated preparation and signing: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T07-04-C (F07-04) [Not tested] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Integration / persistence
Steps: Execute Delegated preparation and signing; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Separation of authority enforced Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T07-05-A (F07-05) [Partial] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Positive
Steps: View obligations and individual assessment requests
Expected: Applicable tasks visible with direct response
Actual so far: Returns workspace, obligations calendar, returns dashboard, Supervisory Actions, Information Requests and My Institution (key persons) open for the Primary User and correctly show nothing outstanding; 'New Return' explains that no return is configured for the licensed sector. No obligation or individual assessment request exists for the QA institution, so a task with a direct response could not be shown.
Gap: None

### T07-05-B (F07-05) [Not tested] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Negative / exception
Steps: For Entity deadlines and F&P workspace: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T07-05-C (F07-05) [Not tested] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Integration / persistence
Steps: Execute Entity deadlines and F&P workspace; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Applicable tasks visible with direct response Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T07-06-A (F07-06) [Not tested] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Positive
Steps: Open case-specific requests and submit evidence/representations
Expected: Response linked to original case with receipt
Actual so far: None
Gap: None

### T07-06-B (F07-06) [Not tested] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Negative / exception
Steps: For Examination and enforcement response: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T07-06-C (F07-06) [Not tested] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Integration / persistence
Steps: Execute Examination and enforcement response; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Response linked to original case with receipt Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T07-07-B (F07-07) [Partial] roles: Public visitor; pre-licensee; primary/secondary user
Scenario: Negative / exception
Steps: For Cross-entity and pre-licence boundary: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: Pre-licence account: returns service shows 'Available to licensed institutions' (EV-E3-26). Primary User: same-value write to own institution record changes nothing, write to own licence refused (403), staff user-list and create-user services 403, cross-institution reads empty; each refused staff page recorded as a security event. Not done: ended/expired/future-dated access refusal (held, S16).
Gap: DEF-E3-80

