# Complete the remaining release gaps

## Scope and safeguards

Continue from the saved checkpoint, not a new whole-project assessment. The checkpoint records 3,716 passing automated tests across 485 files; this is historical evidence, not verification of future changes.

No automatic publication or deployment. Preserve the 19 pending complaint notices, the protected database export folder, genuine business records, approved access and the AML/CFT business-functionality freeze. No automatic staff assignments, broader permissions, bulk credential resets or weakened tests. Do not reopen the completed manual guide unless testing steps change.

## Execution order

1. **Workflow privacy and notification content**
   - Separate permission to read configuration from permission to read the workflow state of an authorised application, return or other record.
   - Update dependent readers without exposing full configuration through a record-state response.
   - Use approved notification templates. Permit only explicitly designated external-facing comments from authorised officers; exclude internal/confidential remarks, validate content and safely render it.
   - Verify application detail, returns, workflow administration, SLA and delegation screens, including authorised and refused users.

2. **Staff scope review and AML/CFT proposal**
   - Re-query the unassigned staff population; produce one consolidated list of accounts, existing roles, approved scope and proposed responsibilities. Treat proposals as unapproved, not grants.
   - Ensure missing scope does not imply cross-regulator access while preserving explicitly approved access.
   - Measure monitoring-register and reviews-due exposure with read-only checks. If confirmed, prepare the smallest correction, rollback and isolated regression evidence. Submit that correction separately for approval; do not resume frozen assessment work.

3. **Database verification and code quality**
   - Inspect the saved database-test failures and runner before reproducing failures in an isolated environment.
   - Classify each failure as an obsolete fixture, environment defect or genuine application/security defect; document its disposition and retain equivalent meaningful assertions.
   - Regenerate managed database types, reconcile actual table and RPC definitions, and remove remaining lint failures without baseline growth.
   - Record every database correction through a version-controlled migration; serialize migration application to avoid conflicts.

4. **Three outstanding business journeys**
   - Complete payment verification and institution provisioning through the authorised licensing and Finance process.
   - Create and complete the outstanding annual-plan journey through normal screens.
   - Complete registration and recovery checks using only the approved QA inbox when real email is necessary.
   - Use authorised QA records and separate actors wherever required. Confirm saved outcomes by read-back; preserve refusal, recipient and duplicate-prevention checks. Never substitute a direct record edit for the browser journey.

5. **Production installation and controlled transfer**
   - Build an explicit approved-record manifest and a dry-run transfer process covering dependencies, identifier mapping, reconciliation, audit and rollback. Transfer nothing without record-level owner approval.
   - Rebuild the installation package after all accepted security migrations. Keep original migration history and exclude QA/test data at installation time.
   - Rehearse on empty isolated databases with FSRA alone and optional regulator packages; compare schema, permissions, configuration and required platform hooks with the final candidate.
   - Keep external notifications, scheduled workers and payments disabled until production configuration and data are verified.

6. **Final release verification and certification updates**
   - Independently assess authentication bypass and recovery risks against the final implementation and published-version compatibility. Report limits; do not equate unit tests with an independent assessment.
   - Run the complete automated suite, database checks, lint, production build and CI gates after the final changes. Verify an actual GitHub run if available; otherwise report that gate as unverified.
   - Run fresh quick and deep security scans against the saved final candidate, distinguish fixed/rechecked/open findings and report disabled checks if present.
   - Update the master workbook and defect register using traceable evidence. Keep historical isolated evidence, current agent verification and independent manual QA results separate.

## Parallel work

Run independent workflow tracing, notification tracing, database-failure classification and authentication review alongside each other. Production-package rebuilding waits for accepted migrations; final scans and regression wait for the saved candidate. Use bounded workers for heavy checks and serialize database changes.

## Completion gates

- Both allowed and refused workflow/notification paths are exercised, with dependent screens preserved.
- Staff proposals are reviewable and no unapproved scope is granted.
- AML/CFT proposal is measured and remains unapplied pending separate approval.
- Database verification, lint, automated tests and the production build pass without weakened checks.
- All three journeys have browser evidence and persisted read-back, or a precise unmet prerequisite.
- Rebuilt production package passes isolated installation and comparison; controlled transfer is reproducible but not automatically executed.
- Independent authentication assessment, actual CI status and fresh security findings are reported honestly.
- Workbook and defect register reflect evidence, not assumptions, and do not overwrite manual QA.

## Checkpoints and handover

Report completed tasks, remaining actionable tasks, completed/total inventory per batch, current test and scan results, measured remaining-time estimates and genuine production blockers. Derive estimates from execution rather than inventing a completion time. Commit completed corrections and evidence during build mode; leave an exact next step if blocked.

## Technical details

Use existing record-authorisation predicates for scoped workflow-state readers; configuration readers retain explicit configuration authority. Notification payloads must distinguish external-facing content from internal remarks at their source and renderer. Regenerate types through the managed tool, never by hand. Keep production builders in `production/tools`, installation output version-controlled, and migration history platform-managed.
