# E3 fast execution: Retests 4–10, then Batches A–D

Approve this to switch to build mode. I'll keep running until the time budget runs out, with no further planning rounds. The uploaded protocol, work order and master workbook use the same baseline as the tracker: 19 modules, 123 features, 369 test cases and 26 journeys. Every result is mapped to their Test/Journey IDs, and failures are logged as New Defects with evidence.

## Order (fastest coverage first)
1. Batch A setup and test: in Form Builder, create and publish one form for the QA-B1 category only (QA regulator). This covers form builder, versioning and preview validation (Retest 9).
2. Retest 4 journey, as QA applicant → QA Officer → QA applicant: start an application, fill the form, upload a document, pay by the simulated gateway and submit. The officer returns it for correction, and the applicant edits, saves and resubmits. Check that a submitted application is locked and a returned one is editable.
3. Retest 5: the fee assessment for that application persists and matches the configured fee and discount rules.
4. Retest 10: publish a QA workflow version and route the application. Approval needs a maker and a different checker (QA Officer → QA Approver), and self-approval is refused.
5. Retests 6–8: run as read-only and permission checks on existing evidence screens where creating data would touch business records. Otherwise run them in the QA scope.
6. Batches A–D: one journey per module family in workbook order, reusing the QA applicant and QA staff. Each blocker is logged and testing moves on.

## Recording
- Update the canonical tracker after each retest and batch, with counts against 123/369/26.
- At the end, write a filled copy of the master workbook (Test Cases status, Journeys, New Defects, Evidence) to Files as `OLRAS_Master_Certification-E3.xlsx`.

## Guardrails
- QA identities and the QA regulator only. No real emails (checked after each journey), no app publishing, and no changes to business records.
- Backend or database gaps are recorded for approval, not changed.
- D2, SEC-01 A/B/C and AML-CLOSE-08 stay unchanged.
