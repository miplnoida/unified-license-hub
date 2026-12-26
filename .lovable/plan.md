# Final administrator configuration and production-readiness verification

## Goal and boundaries
Complete the approved main-project configuration, targeted verification and certification reconciliation in one execution pass. Timebox independent blockers to 5–8 minutes and target 60–90 minutes for safely executable work. No new development draft, automatic acceptance, publication or deployment.

Preserve business records, ownership, forms, fees, existing workflows and standard roles. Keep mandate enforcement off and AML/CFT frozen. Never progress real applications for demonstration, bypass authentication, reset Aarti's password, send real emails, charge payments or restore over main.

## Verified starting point
- Current checked-out main commit is `455c0f927`; its immediate predecessor is `e8c531aa6`.
- Both approved restricted roles exist, are active, contain exactly the brief's eight and twelve permissions respectively, and have zero active holders.
- Aarti Saraswat retains Licensing Analyst; Anisha Thakur retains Licensing Supervisor. Use their verified employee IDs, not similarly named accounts.
- The ten named Saint Lucia sectors are active. Real Estate is active and has no owning regulator. A further active Apex sector, RT- Information Technology, is not approved for these grants and must not be added.
- The four named applications are submitted, have workflows and current steps, and are assigned to Apex or International Bank Regulators as specified.
- Workbook v25 has exactly 369 case rows: 362 PASS (254 main, 108 isolated draft), three Not tested, three Blocked and one Partial. Its summary also contains stale historical notes; derive new totals from case rows.
- Saved regulator-sector evidence records T01-04-B/C PASS and T01-04-A Partial; v25 still marks all three Not tested. Historical regulator-sector result is 99/100; E-04 is incomplete.
- Saved final Real Estate evidence records 3,652/3,669 automated tests passing, with 17 failures. This is historical, not a new main run.
- The available authenticated session identifies Anisha, not Rohit. Administrator configuration is blocked until Rohit personally signs in.
- A live migration-history query returned 1,606 rows, unlike the brief's 408 implementation changes. Reconcile the migration journal and applied history before making a completeness claim; do not modify history to force the expected count.

## 1. Baseline and administrator configuration
First refresh main/version status and reconcile migration provenance. Capture existing employee roles, portfolios, duties, effective permissions and preservation fingerprints.

Use only Rohit's personally authenticated Super Administrator session. If unavailable, continue independent read-only work and give these remaining screen actions:
- Administration → People & Access → Operating Structure → People & Responsibilities. Select the verified employee; Add responsibility → A sector; choose Selected areas of work and only Licensing & Authorisation. Edit the resulting regulator card to add its approved remaining sectors, keeping existing selections.
- Aarti: Apex Education & Training and Real Estate, International Bank Regulators AI Investment, and the ten individually selected Saint Lucia sectors in the uploaded brief, including Demo sector.
- Anisha: Apex Education & Training and Real Estate, and the nine Saint Lucia sectors excluding Demo sector. Preserve all three existing International Bank Regulators sectors.
- For Real Estate explicitly select/check Apex in the responsibility form; never alter the sector master or employee home regulator.
- Administration → People & Access → Employees → employee row menu → Edit roles. Preserve existing roles; add only Licensing Officer — Licensing Operations for Aarti and Approver — Licensing Decisions for Anisha.

Do not recreate existing mandates, roles or workflows. Before each save confirm the exact permission sets. After each save reload, check exact scope, duplicates, effective dates, Rohit audit attribution, unchanged existing grants and no cross-functional expansion. Refused saves are blockers, never invitations to bypass.

## 2. Actual coverage and targeted main verification
Recalculate open application coverage from the current population; distinguish record access, Officer Review eligibility, final-decision eligibility and business readiness. Compare with 17/19 and 14/19 projections without forcing those counts. List uncovered records/stages and independent-approver gaps.

For APP-2026-002027, 002033, 002041 and 002045 read the stage definitions, eligible actors, payments and readiness. Preserve all submitted data, ownership and payments. Hold final decisions requiring the brief's outstanding Finance, fee and Fit & Proper actions.

Use existing authorised synthetic QA personas/fixtures for officer review, independent final approval, no skipped review, self-approval refusal including applicable Super Administrator paths, cross-regulator/sector denial, cross-functional denial, effective-date boundaries and Apex-only Real Estate scope. Verify applicant, institution, Finance and read-only access remain intact. Confirm QA email suppression before record-changing checks. Reuse existing scripts after inspecting safety; no real application transitions.

Aarti must personally complete initial password change. Missing authorised personas hold only the dependent checks.

## 3. Master certification and scheduled escalation
- Reconcile all 369 case rows against saved evidence. Restore T01-04-B/C only where their exact criteria and evidence support PASS; label isolated-draft provenance. Do not call them main verified without a main check.
- T01-04-A: inspect supported non-AML policy and simulation functionality. Demonstrate draft, simulation, independent approval, activation, history and retirement using governed QA operations. If integration is genuinely missing, reuse the existing engine with only a narrow approved integration and focused tests. Never alter AML/CFT or invent a parallel engine. Retain Partial if the full journey remains unproven.
- T19-06-A/B/C: inspect supported backup metadata/retention and access. Restore only an authorised backup to an existing separate non-production database; compare representative data, permissions, configuration, migration history and availability. Measure against 24-hour RPO and four-hour RTO. Missing backup/access/environment means Blocked with exact resolution; no main restore or new app draft.
- T19-07-A: review telemetry and prior evidence, identify verified slow paths and apply only scoped non-AML optimisation if warranted. Run 20 sessions only in an approved isolated safe environment. No main load run or resource resize. Record the workbook threshold, latency/errors and repeatability; otherwise retain Partial.
- E-04: inspect an approved QA workflow and actual scheduled job. Observe a genuine deadline passing, automatic execution, regulator/function-scoped recipients and deduplication on a subsequent run. Never backdate, manually dispatch or change global timing. If elapsed time exceeds the turn, record the exact continuation condition; claim no ongoing work after the turn ends.

## 4. Security and focused corrections
Read the known AML/CFT portfolio-report defect and verify its current behaviour read-only. If present, document the smallest proposed correction and affected regressions, without implementation under the freeze.

Inspect the saved 17 automated failures and relevant current code. Separate obsolete assertions from real defects using evidence, not assumptions. Fix only confirmed non-AML defects within the brief, with regression tests; do not delete, skip or weaken tests. Hold security-policy changes needing owner approval.

Any necessary correction is narrow, additive, version-controlled and has rollback instructions. Never rewrite generated migration history, alter unrelated standard grants or repair unrelated modules for architecture alone.

## 5. Evidence and final gate
Create the next unused workbook version, expected v26, preserving layout and historical results. Use formulas for totals, recalculate and validate all 369 rows. Distinguish main verified PASS, isolated-draft PASS, Partial, Blocked and Not tested; keep the separate 100 checks separate.

Update the functional tracker, defect register, roadmap, regulator-sector results and administrator evidence after completed groups. Produce one consolidated report with all twelve requested sections, exact remaining blockers and a main manual-QA checklist.

Run focused app tests with at most two workers, affected read-only permission checks, and final build/typecheck verification. Report actual current counts and unchecked areas. No AML certification rerun or production load test.

Final recommendation is Production GO only when all mandatory evidence and operational prerequisites are met; otherwise NO-GO with precise blockers. Do not equate accepted implementation or historical PASS counts with production readiness.

## Technical execution
Use supported configuration screens with authenticated browser testing; live inspection uses read-only Cloud queries. No direct administrator data writes. Read relevant skills and folder guidance before implementation. Preserve concurrent main changes, keep completed evidence in project review files and requested deliverables in Files, and commit only intentional execution changes in build mode.

## Dependencies that do not stop independent work
Rohit's personal sign-in; Aarti's own password change; existing authorised QA personas; backup and separate restore environment; approved isolated load environment; genuine scheduler elapsed time; authorised business decisions; separate AML/CFT correction approval.
