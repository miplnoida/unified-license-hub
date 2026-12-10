# EV-E4-39 isolated run - Batch A (33 Partial + 7 Blocked), 9 Dec 2026, 09:25-09:40 UTC

Environment: draft "QA Certification EV-E4-39", its own test database, code at commit `e168c6c83`, database changes up to
`0089_paypal_checkout_versions_attempt_binding_events.sql`. Personas as in `batch-1-licensing-journey.md`, plus a third self-registered
applicant C (`qa-iso-registrant-c`, registration left pending on purpose). No email sent (0 emails dispatched).

## Run in this batch

### T08-02-B Payment receipt - negative: Partial -> PASS (isolated draft, own test database)

Record under test: the Finance-verified offline payment of APP-2026-000001 (EC$ 750.00). Script `scripts/n2.py`, `scripts/n3.py`, `scripts/n1.py`.

| Who | Attempt | Result |
|---|---|---|
| Signed out | verify, Finance decision, change, withdraw, new payment, delete | all 401 |
| Applicant B (other applicant) | read A's payment | 0 rows |
| Applicant B | verify / Finance decision | refused "You are not authorised to verify this payment." |
| Applicant B | withdraw / new payment on A's application | refused "You do not have access to this payment / application." |
| Applicant A (payer) | verify own payment / Finance decision | refused, not authorised |
| Applicant A | withdraw after verification | refused "Only payment details that have not yet been submitted can be withdrawn." |
| Applicant A | second payment for the same application | refused "This application is closed and cannot accept a new payment." |
| Applicant A | invalid method, negative amount, empty reference | refused "Select a valid offline payment method." |
| Reviewer, Approver | verify / Finance decision | refused, not authorised (the approver cannot stand in for Finance) |
| Everyone signed in | direct change or delete of the payment | 403 |
| Applicant A, on screen | Submit payment without proof | button disabled; double-click on Submit payment created one payment |

After all attempts: still one payment, EC$ 750.00, Completed / verified. Valid path (Batch 1): declared once by the payer, verified once by Finance.

### T03-01-B New institution registration - negative: stays Partial (supporting evidence)

The part recorded as missing on 2 Dec is now evidenced here: signed-in non-officers (applicants A and B) approving the pending registration C -> 403;
an officer who is not the step's role (Approver) -> 403 "Only Licensing Officer can act on this step"; acting on an already approved registration -> 409
"Registration is in 'approved' status"; unknown action -> 400; direct status change by anyone -> 401/403. Registration C still pending, registration 1 still approved.
Status kept at Partial because the signed-out part was not repeated in this environment and DEF-E4-27 is open.

## Not run in this batch

Most Partial and Blocked cases are the unfinished remainder of a record that exists only in the shared environment (the QA licence LIC-2026-000168,
the QA institution, examination EXM-2026-00029, the QA findings and complaints), or wait on a defect that is not fixed. They are listed, not forced.

| Test ID | Status (unchanged) | Position |
|---|---|---|
| T02-05-C | Partial | Not run yet - remaining part continues an existing record of the shared environment; here it needs the upstream record rebuilt first |
| T02-06-B | Partial | Not run yet - expired code, lockout and refusal audit need a dedicated session-recovery run |
| T03-01-B | Partial | Run in part - the missing refusals now evidenced here; stays Partial (signed-out part was not repeated here; DEF-E4-27 open) |
| T04-05-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-26; here it needs the whole upstream record rebuilt first |
| T05-01-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-49; here it needs the whole upstream record rebuilt first |
| T05-03-A | Partial | Not run yet - remaining part continues an existing record of the shared environment; here it needs the upstream record rebuilt first |
| T05-04-A | Blocked | Not run - blocked by an open defect (DEF-E3-56) that is not fixed in this draft; would be blocked here too |
| T06-01-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-17, DEF-E3-27; here it needs the whole upstream record rebuilt first |
| T06-06-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-70, DEF-E3-71; here it needs the whole upstream record rebuilt first |
| T06-06-B | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-74; here it needs the whole upstream record rebuilt first |
| T06-08-C | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-33; here it needs the whole upstream record rebuilt first |
| T07-03-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-80, DEF-E3-51; here it needs the whole upstream record rebuilt first |
| T07-03-B | Partial | Not run yet - remaining part continues an existing record of the shared environment; here it needs the upstream record rebuilt first |
| T07-03-C | Partial | Not run yet - remaining part continues an existing record of the shared environment; here it needs the upstream record rebuilt first |
| T07-05-A | Partial | Not run yet - remaining part continues an existing record of the shared environment; here it needs the upstream record rebuilt first |
| T07-07-B | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-80; here it needs the whole upstream record rebuilt first |
| T08-01-A | Partial | Not run yet - remaining part continues an existing record of the shared environment; here it needs the upstream record rebuilt first |
| T08-02-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-82; here it needs the whole upstream record rebuilt first |
| T08-02-B | Partial | **Run - PASS here** (see below) |
| T09-02-A | Blocked | Not run - blocked by an open defect (DEF-E3-48) that is not fixed in this draft; would be blocked here too |
| T09-03-A | Blocked | Not run - blocked by an open defect (DEF-E3-80, DEF-E3-51) that is not fixed in this draft; would be blocked here too |
| T10-02-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-42; here it needs the whole upstream record rebuilt first |
| T10-07-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-44; here it needs the whole upstream record rebuilt first |
| T12-01-A | Blocked | Not run - blocked by an open defect (DEF-E3-81) that is not fixed in this draft; would be blocked here too |
| T12-01-B | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-83; here it needs the whole upstream record rebuilt first |
| T13-01-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-55; here it needs the whole upstream record rebuilt first |
| T13-02-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-54, DEF-E3-64; here it needs the whole upstream record rebuilt first |
| T13-03-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-51; here it needs the whole upstream record rebuilt first |
| T13-06-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-60, DEF-E3-62; here it needs the whole upstream record rebuilt first |
| T13-06-B | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-60, DEF-E3-62; here it needs the whole upstream record rebuilt first |
| T14-02-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-58, DEF-E3-51; here it needs the whole upstream record rebuilt first |
| T14-03-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-51, DEF-E3-53; here it needs the whole upstream record rebuilt first |
| T14-04-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-59; here it needs the whole upstream record rebuilt first |
| T15-01-C | Partial | Not run yet - remaining part continues an existing record of the shared environment; here it needs the upstream record rebuilt first |
| T15-04-A | Blocked | Not run - blocked by an open defect (DEF-E3-67) that is not fixed in this draft; would be blocked here too |
| T15-08-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-63; here it needs the whole upstream record rebuilt first |
| T17-01-A | Blocked | Not run - blocked by an open defect (DEF-E3-53) that is not fixed in this draft; would be blocked here too |
| T17-03-A | Blocked | Not run - blocked by an open defect (DEF-E3-45) that is not fixed in this draft; would be blocked here too |
| T18-06-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-73; here it needs the whole upstream record rebuilt first |
| T19-01-A | Partial | Not run yet - remaining part depends on an existing record of the shared environment and on open DEF-E3-68, DEF-E3-69; here it needs the whole upstream record rebuilt first |
Totals after this batch: **88 PASS / 32 Partial / 7 Blocked / 218 Not tested / 24 Frozen** (369). Journeys 0/26.
