# Emergency Functional Certification — Plan

## Phase 0 (this turn after approval): Baseline and blocker report only — no changes
1. Record current HEAD and compare with certification baseline and last tested commits (`cde0e18d2`, `c9d602c6b`); report deployed-frontend SHA as unverifiable if no source is readable.
2. Reconcile the workbook (19 modules, 7 cross-module journeys) against `functional-tracker.md`, Batch 1/2 results and gap register. Classify every feature: Verified / Built but unverified / Partial / Missing / Blocked. Only reuse evidence that meets the protocol (real browser, persisted, read-back); page loads and mocked writes stay "unverified".
3. Blocker register: root cause, affected features, required change, risk, rollback, approval hold. Known blockers to carry forward:
   - A: workflow creation function cast error (all workflows blocked).
   - B: three read functions marked STABLE that create temp tables (Communications, Entity 360 timeline, F&P positions).
   - C: employee creation sends portal-access notices to everyone (blocks ordinary-role accounts).
   - Held (unchanged unless you release them): correction-save, report register reads, Returns writes, SEC-01 A/B/C, public register access, application visibility.
4. Deliver `.lovable/reviews/certification-baseline.md` plus a short chat summary, then stop.

## Approval gate
One grouped request listing, per item: exact change, impact, rollback, QA accounts/records needed (synthetic QA entity, distinct applicant/licensee/officer/reviewer/approver accounts, how to avoid real emails). Nothing runs until you approve.

## Phase 1+ (only after approval)
- Apply approved fixes, rerun the failed scenario, targeted regression.
- Run 19 module journeys and 7 cross-module journeys through the browser with distinct roles; record record IDs, before/after, role, timestamp, audit rows (read-only checks).
- Final report: module status, workbook-mapped results, defects/severity, fixes retested, open dependencies, journey outcomes, full regression, remaining work.

## Constraints kept
No SQL, migrations, deploy, communications or publishing without separate approval; AML-CLOSE-08 freeze untouched; all holds preserved; no module marked complete with untested or blocked parts.
