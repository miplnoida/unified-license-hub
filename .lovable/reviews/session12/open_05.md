### T05-01-A (F05-01) [Partial] roles: Entity signatory; individual; assessor; committee
Scenario: Positive
Steps: Initiate assessment for director, controller or key functionary
Expected: Person and appointment linked to application/entity
Actual so far: Individual registered (duplicate check ran) and triggered assessment initiated by Fit & Proper Officer; draft persisted. Not linked to an application/entity; later stages not run.
Gap: DEF-E3-49

### T05-01-C (F05-01) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Integration / persistence
Steps: Execute Case initiation; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Person and appointment linked to application/entity Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T05-03-A (F05-03) [Partial] roles: Entity signatory; individual; assessor; committee
Scenario: Positive
Steps: Record checks, conflicts, qualifications and adverse findings
Expected: Source evidence and rationale attached
Actual so far: Screening ran 7 checks; 4 low hits each closed as false positive with a reason, persisted. No source documents attached.
Gap: None

### T05-03-B (F05-03) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Negative / exception
Steps: For Due diligence: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T05-03-C (F05-03) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Integration / persistence
Steps: Execute Due diligence; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Source evidence and rationale attached Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T05-04-A (F05-04) [Blocked] roles: Entity signatory; individual; assessor; committee
Scenario: Positive
Steps: Review votes, recusals, determination and override
Expected: Authorized decision with justification and history
Actual so far: Assessment cannot move from screening: 'Refer to committee' and 'Record determination' stay disabled with no open findings; determination is refused in this state; creating a committee is refused for the supervisor role (DEF-E3-56).
Gap: DEF-E3-56

### T05-04-C (F05-04) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Integration / persistence
Steps: Execute Committee and decision; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Authorized decision with justification and history Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T05-05-A (F05-05) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Positive
Steps: Set conditions and schedule reassessment
Expected: Due tasks and status update on person and entity
Actual so far: None
Gap: None

### T05-05-B (F05-05) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Negative / exception
Steps: For Conditions and reassessment: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T05-05-C (F05-05) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Integration / persistence
Steps: Execute Conditions and reassessment; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Due tasks and status update on person and entity Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

### T05-06-A (F05-06) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Positive
Steps: Approve key-person appointment or cessation
Expected: Approved persons register reconciles with appointments
Actual so far: None
Gap: None

### T05-06-B (F05-06) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Negative / exception
Steps: For Register synchronization: attempt operation with missing/invalid input, unauthorized actor or wrong state; record which checks apply and retry with valid inputs.
Expected: Applicable invalid operation blocked server-side; no unauthorized mutation; actionable error and audit where required.
Actual so far: None
Gap: None

### T05-06-C (F05-06) [Not tested] roles: Entity signatory; individual; assessor; committee
Scenario: Integration / persistence
Steps: Execute Register synchronization; reload, sign out/in as next authorized role, inspect canonical record and connected module/report.
Expected: Approved persons register reconciles with appointments Persisted record, scope, audit and related data reconcile; no manual DB intervention.
Actual so far: None
Gap: None

