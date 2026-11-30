# E3 fast execution: Retests 4–10, then Batches A–D

Approve this to switch to build mode and start right away. The manual duplicate detection fix is already applied and retested (migration e3_d3f1_detect_canonical, tracker 12:15 UTC).

## Order (fastest coverage first)
1. Batch A setup and test: in Form Builder, create and publish one form for the QA-B1 category only (QA regulator). This covers form builder, versioning and preview validation (Retest 9).
2. Retest 4 journey, extended to approval and licence issuance: QA applicant starts, fills, uploads, pays by simulation and submits → QA Officer returns it for correction → applicant edits, saves and resubmits → maker-checker approval → licence issued. Check that a submitted application is locked and a returned one is editable.
3. Retest 5: the fee assessment for that application persists and matches the configured fee and discount rules.
4. Retest 10: publish a QA workflow version and route the application. Approval needs a maker and a different checker (QA Officer → QA Approver), and self-approval is refused.
5. Retests 6–8: real create, edit and submit actions on isolated QA records. Read-only checks are only for features that are genuinely read-only, and are marked "Read-only verified".
6. Batches A–D: every applicable feature and test case in the workbook. One journey is mapped to many test IDs where that is justified. Failures get a defect ID with a proposed fix and rollback, and testing moves on. If the time limit is reached, the exact continuation Test/Journey IDs are recorded.

## Recording
- Update the canonical tracker after each retest and batch, with counts against 123/369/26.
- Build `OLRAS_Master_Certification-E3.xlsx` from the original workbook in Files, keeping every sheet, ID and formula. Status values: Passed, Failed, Blocked, Not tested, Deferred/frozen, Read-only verified, Fully functionally verified. Untested features are never marked passed.

## Guardrails
- QA identities and the QA regulator only. No real emails (checked after each journey), no app publishing, and no changes to business records.
- Backend or database gaps are recorded for approval, not changed.
- D2, SEC-01 A/B/C and AML-CLOSE-08 stay unchanged.
