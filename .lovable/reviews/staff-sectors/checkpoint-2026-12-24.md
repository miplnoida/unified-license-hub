# Checkpoint 24 Dec 2026 (draft only)
Recommendation: HOLD. No scenario or case is formally signed off until its full criteria and read-back are recorded.

## Shown on screen this session (evidence/)
- S1-S9: three sectors kept, three officers under Banking, single-sector removal, no duplicate.
- S13, S14: applications submitted and assigned to Officers A and C. S17, S18: reassigned A <-> C; applicant, regulator, workflow, classification and fee record unchanged.
- S21-S23 partly: server refusals for out-of-sector, ended, read-only, finance, wrong-step and signed-out callers; nothing changed.
- Registration correction (T03-01) and workflow setup (T01-05) exercised; not signed off.

## State of the practice applications
- APP-2026-000001 rejected (caused by the action-editor defect), APP-2026-000002 at Final Decision (approved at step 1 by officer-107, see below),
  APP-2026-000003 submitted with Officer A, APP-2026-000004 returned for correction. No fee verified, no licence issued.

## Open finding (security, needs decision)
- officer-107 (another regulator, no responsibility recorded) could list and approve step 1 of APP-2026-000002. Not yet compared with the main app.

## Defects fixed
1 sector without regulator (0331) 2 cancelling a planned responsibility (0332) 3 sector lead never recognised 4 End confirmation closed without saving
5 lead could not be removed 6 returned registration could not be corrected 7 corrected address not reaching the record (not retested on screen) 8 action editor kept a wrong outcome

## Known, not fixed
- Publishing a form logs a refused write; the published version has no stored field rows (the form itself works).
- Registration references are blank in the open-work list (0330 reads registration_number; the reference is in registration_reference).
- db/snapshots/02 needs a patched copy to load.

## Continue
scripts/lib.py first (copy scripts to /tmp/ss). Next: applicant corrects APP-4, A approves, approver refused before Finance, Finance verifies, approver issues.
