# Final development and security closure

## Objective and starting point

Resume the saved release candidate without restarting completed work. Aim to leave only independent manual QA and unavoidable commissioning, approval or external-service dependencies before the 31 December go-live.

The uploaded brief reports GitHub run #2082 against `de85639d88bbaead08879ac95f1414256b5dbd2f`: 3,729/3,730 frontend tests passed, 145 lint entries above baseline, and database/service tests blocked by CLI installation. Treat those as reported results until the run is retrieved. The current repository is clean at that commit. Its workflow still uses unpinned Bun and CLI versions. The installer contains forward corrections, but inclusion and completeness of 0435 must be verified against the accepted migration rather than inferred from its filename. The transfer tool currently validates an offline manifest only.

## 1. CI and code quality first

- Retrieve the actual seven-job CI results and preserve failure logs; do not repeat successful checks until related changes require regression.
- Fix the missing ripgrep prerequisite; pin verified compatible Bun, CLI and other required tools, addressing installation and release rate-limit failures without skipping jobs.
- Correct the reported lint excess using real generated types and properly typed code. Never enlarge the baseline, suppress genuine errors or relax assertions.
- Run affected tests as corrections land; finish with the complete frontend suite, type checking, production build, lint, RBAC and rule-engine gates and all seven GitHub jobs.

## 2. Security closure

- Complete configuration-versus-record workflow readers across applications, registrations, returns, approvals, SLA and delegation. Only explicit configuration permission exposes definitions; authorised record viewers retain needed state. Test both UI and server refusals.
- Complete staff scope enforcement using existing approved functional responsibilities. Reconcile the earlier 67-account claim with the saved 52-account review list; report actual populations and unresolved decisions. Missing scope fails closed; never auto-assign regulators, roles or permissions.
- Complete and adversarially review the forced-password-change boundary across protected requests, services and files. Include matching sign-in and completion services in the release candidate, preserving published compatibility until coordinated rollout. Verify direct authentication, recovery-only sessions, expired/reused links, codes, lockout and new-account passwords without real emails or credential resets for genuine users.
- Verify approved-template notifications, explicitly authorised external comments, sanitisation and recipient scope with mocked delivery. Never expose internal remarks or release the 19 held complaint notices.
- Verify correspondence records and attachments for anonymous and unauthorised callers; include the exact 0435 correction in the installer.
- Preserve the approved AML/CFT portfolio/totals correction. Measure monitoring/reviews-due exposure read-only; prepare only the smallest additional correction with impact, regression and rollback evidence. Do not apply additional AML/CFT access changes without separate approval or resume frozen business work.
- Reconcile the reported 12 dependency advisories with current evidence, apply compatible fixes and test affected document, upload, export and navigation paths. Document any genuine remaining exposure.

## 3. Isolated database and service verification

- Replay the complete preserved history on an empty isolated database using supported tooling. Resolve ordering and compatibility defects with reproducible, non-destructive corrections; preserve historical migration integrity.
- Run the complete pgTAP and required service suites. Classify each failure as an environment issue, obsolete fixture or real defect, correcting it without weakening security coverage.
- Verify access policies, functions, grants, constraints, triggers, transaction integrity, separation of approval and duplicates. Verify scheduled task outcomes and recipient selection without external delivery or losing historical obligations.
- Never reset, restore or load-test the shared development or published database. Retain the runner's local-only boundary.

## 4. Outstanding functional journeys and performance

Complete normal browser journeys with approved QA identities, persisted read-back, reload and next-stage checks:
1. Licensing approval → Finance verification → institution creation → licence recognition → portal access, preserving both prerequisites.
2. Annual supervisory plan creation → workflow completion → saved read-back.
3. Registration → email verification → sign-in → password creation/recovery, using isolated or mocked delivery; identify any unavoidable real-provider verification dependency.

Then close confirmed remaining defects in Fit & Proper, examination scope, non-AML simulation, notifications/escalations, renewals/variations, returns, complaints, findings, enforcement, supervision/conduct and configuration. Use the existing 19-module defect inventory; do not restart all passed cases or substitute direct data edits for business actions.

Preserve completed list optimisations. Measure affected sign-in, staff, application, institution, licence, complaint and dashboard paths. Run repeatable concurrent-user tests locally, including 20 sessions where the isolated environment supports them, recording errors, timings, limitations and unchanged access scope.

## 5. Final production package and controlled transfer

- Rebuild after final accepted corrections; include schema, access rules, storage, platform hooks, strict authentication and matching service code. Keep development-only compatibility staging out of production.
- Initial active regulator: Saint Lucia FSRA. Apex, International Bank Regulators, ABC Prudential Authority and FSC Conduct Authority remain separately selectable, inactive packages.
- Include approved master configuration only; exclude QA/demo accounts, test institutions/transactions, unconfirmed sectors, development endpoints and credentials. Keep workers, external delivery and payments disabled pending commissioning approval.
- Extend transfer tooling beyond offline validation: record-level owner approval, dependency validation, explicit identity mapping, target reconciliation, audit trail, rollback and isolated synthetic dry-run evidence. No genuine record is selected or transferred automatically.
- Rehearse empty installation with FSRA alone and all optional packages; compare against the final candidate with zero unexplained differences. Distinguish SQL rehearsal from hosted authentication/storage verification.
- Finish setup, secrets, deployment, rollback, backup/recovery and installation checklists. Do not install on actual production or transfer real records without approval.

## 6. Final verification and handover

Run final frontend, database and service suites; lint/type/build, RBAC/rule checks; successful GitHub CI; fresh quick and deep security scans on the saved final candidate; and separate adversarial authentication review. Keep scanner completion and independent human certification distinct.

Reconcile the defect register and certification workbook from evidence. Update only changed steps in the existing 369-case guide, verify QA account/sample-file readiness and keep manual QA unclaimed. Save and commit each completed implementation batch and its evidence.

## Execution safeguards and reporting

In build mode, parallelise independent code, isolated-test, package and review work; serialise shared migrations and avoid overlapping heavy jobs. Start with the CI prerequisite correction and the current lint failures, alongside independent workflow/authentication reviews. No further broad assessment or redesign.

Every 30 minutes of active execution report completed work, actual remaining tasks, test/security results, GitHub status, package status, precise blockers and evidence-based time estimates. Do not invent completion percentages or promise an unattended continuation.

Never publish/deploy, reset shared data, send real testing emails, execute real payments, expand employee authority or touch `database_export_08_12_26`. Preserve AML/CFT freeze and the 19 held notices. If work stops, save the exact next step and remaining inventory with latest verified results.

Final acceptance requires all in-scope defects closed, every required automated/CI gate green, no unresolved critical/high-risk issue without explicit documented exception, all three journeys verified, complete rehearsed installation and transfer tooling, current certification documents and committed evidence. Otherwise report NO-GO with precise dependencies; manual QA remains independent.
