# Continue the approved release work

Continue the existing implementation, not a new scope or another assessment cycle. Use the owner's seven priorities below. Implementation is paused only because this conversation is currently in plan mode.

## Order and completion gates

1. **Authentication and recovery.** Close the direct authentication bypass for accounts that have not yet signed in through the updated application. The saved work list still identifies this as unresolved; the sign-in implementation retains legacy-password conversion. Do not bulk reset genuine users or introduce an unapproved experimental authentication mechanism. Verify new and existing accounts, wrong-password lockout, deactivated users, session boundaries, OTP, setup links, password change, recovery expiry and single-use links. Independently review every externally reachable authentication path before claiming closure. If a supported platform control or owner-supplied configuration is required, identify that dependency explicitly.

2. **Production installation package.** Finish the existing structure and configuration exporter. Independently inspect and install the final package on an empty isolated environment. Check schema, functions, access rules, configuration dependency closure and environment-independent setup. Initial production configuration contains Saint Lucia FSRA and confirmed sectors only. Apex, International Bank Regulators, ABC and FSC remain separately selectable, inactive packages. Verify that excluded sectors, QA accounts, test institutions, simulated payments, test applications and test-only settings are not created, including through triggers or configuration snapshots. Preserve historical migrations without blindly replaying their business/test inserts. Keep notifications, workers and payments disabled through initialization. Provide manifest, checksums, setup instructions, controlled approved-record transfer instructions and reproducible installation evidence. A rehearsal using platform stubs is not proof of actual managed-platform authentication, storage or worker compatibility.

3. **Performance.** Complete the existing list optimizations and repeatable isolated concurrent-user tests with production-sized synthetic records. Measure authentication and representative lists at five simultaneous users, then the required certification workload where safely supported. Compare access populations before and after every authority-sensitive optimization. Report timings, failures and isolated hardware limitations. No load testing or resizing of the shared service.

4. **Functional defects and journeys.** Reconcile the remaining defect inventory against saved evidence without repeating completed assessments. Fix actionable defects and exercise affected user journeys, prioritizing payment/Finance verification and institution provisioning, annual plan creation, registration and the supervision loop. Licensing approval and Finance verification remain mandatory. Cover critical cross-module journeys across the 19 modules; retain explicit blocked statuses for business decisions, frozen work and independent manual QA.

5. **AML/CFT proposal only.** Prepare the smallest portfolio-security correction and its validation/rollback approach separately for owner approval. Preserve the freeze: do not apply, merge, change AML records or run frozen certification. Preparation does not authorize the correction.

6. **Final release checks.** Finish remaining dependency and lint corrections without weakening checks or enlarging the baseline. Run the relevant automated and database regressions, typecheck/build checks and CI gates against the final candidate. Verify the actual GitHub run when accessible; otherwise report that external verification as unavailable. Run fresh quick and deep security scans after final changes; disclose findings and scan coverage, leaving frozen findings separate. Keep automated, agent-run, independent review and human QA evidence distinct.

7. **369-case manual guide.** Use the existing master certification workbook and sample-file archive. Give every case exact prerequisites, login/persona, screen navigation, example values, expected outcome, evidence to capture and cleanup. Mark frozen or blocked cases clearly and preserve the workbook's independent manual-check columns. Check all 369 unique case IDs are covered and sample filenames match the archive.

## Parallel execution

After build approval, delegate independent read-only investigation and independent package/authentication review while implementing the highest-priority actionable correction. Prepare guide content alongside critical work where supported. Do not duplicate investigations, run competing heavy workloads, or call an agent review independent human certification.

## Checkpoint and reporting

At the next 30-minute execution checkpoint, report work completed since the previous update, remaining actionable tasks, completed/total inventory and percentage per batch, current test and security evidence with timestamps, estimated remaining execution time per batch, expected technical completion time and genuine production blockers. Derive percentages from enumerated completion gates rather than elapsed time. If inventory or execution evidence is incomplete, state that no defensible percentage or completion time is available yet.

## Safeguards

Keep the 19 complaint notices pending with history, deadlines and audit intact. Assign nobody extra complaint authority. Leave `database_export_08_12_26` untouched. Preserve existing functionality, business records, configuration and migration history. Save changes and verification evidence continuously, and commit implementation changes in build mode. Do not publish or deploy automatically. Target a stable release candidate before Monday's independent manual QA; do not promise completion before the unresolved gates are proven.
