# OLRAS consolidated functional tracker (updated 27 Nov 2026)

Evidence levels: **E2E** = real browser write journey · **UI** = browser read-only, writes blocked · **ISO** = isolated or mocked test · **SRC** = source only. Only E2E counts as full functional verification.

| Module | Feature / workbook | Result | Defect | Fix | Retest | Blocker | Approval |
|---|---|---|---|---|---|---|---|
| 01 Config & master data | F01-01/02/06 | E2E pass (QA records) | Excel import, regulator switch, toast | Fixed | Pass (toast SRC) | — | — |
| 01 Form Builder | F01-03 | E2E draft + ISO 11 tests | Import fields lost | Fixed | Pass | Publishing not approved | — |
| 01 Workflow Designer | F01-04/05 | BLOCKED | Create function casts to a removed type | — | — | Backend | A |
| 02 Users/Roles | F02-05, F19-02 | Roles E2E; employees BLOCKED | Employee gets licensee notice | — | — | Backend | C |
| 02 Fees | F08 config | E2E pass | Calc rule without expression | Fixed | SRC | — | — |
| 03 Registration & Entity 360 | F03-01..06 | UI pass (22 sections) | Regulatory history 400 | — | — | Backend | B |
| 03 Person 360 | F03-04 | UI pass | Raw error code | Fixed | ISO | — | — |
| 03 Public register | F07 | UI | False "no matches" | Fixed | UI pass | Signed-out search not permitted | D (held) |
| 04 Applications | F04-01..07 | UI pass (11 tabs) | Communications tab 400 | — | — | Backend | B |
| 05 Fit & Proper | F05-01..06 | UI pass (hub + 14 pages) | — | — | — | Write tests | — |
| 06 Licensing lifecycle | F06 | UI: register, statuses, next actions | — | — | — | Write tests | — |
| Returns | F09 | UI: queue + filing (9 tabs) | — | — | — | Validation-rule saves 403 | D (held) |
| Payments / penalties | F08 | UI: list, penalty → enforcement link | — | — | — | No real payments | — |
| Prudential / assessments / actions | F10/F11 | UI: assessment (5 tabs), actions | — | — | — | — | — |
| Planning / examinations | F12/F13 | UI: plans, exam detail (6 tabs) | — | — | — | — | — |
| Conduct findings / investigations | F14/F15 | UI (7 tabs) | Correspondence tab 400 | — | — | Backend | B |
| Complaints | F15 | UI: list (22) | — | — | — | — | — |
| Enforcement | F16 | UI: detail (7 tabs) | — | — | — | — | — |
| Appeals | F06-08 | UI: APL-2026-000001 shown | — | — | — | No new appeal data | — |
| Correspondence | F17 | UI: inbox + thread (4 tabs) | — | — | — | — | — |
| Documents | F18 | UI: registry + detail | — | — | — | — | — |
| Notifications | F19 | UI: events, templates, settings | — | — | — | Real sends forbidden | — |
| Reports & dashboards | F20 | UI: catalogue (6 tabs); 44/46 opened earlier | — | — | — | Register grants held | D (held) |
| Audit | F21 | UI (earlier error-state fix) | — | — | — | — | — |

Sweep 27 Nov: 132 remaining-module pages opened signed in, 0 page crashes. 8 write attempts were blocked, so nothing was saved. Legacy addresses redirect to their current pages as intended.

**Not certified.** Write journeys outside Batch 1, workflow creation, ordinary-role access and the held security packages remain open.
Approvals A–D: `consolidated-approval-request.md`.

## Batch E1 — 2026-11-30 (approved fixes A, B, C, D4, E)
| Item | Result | Evidence |
|---|---|---|
| A workflow create | **PASS (browser, persisted)** | QA super admin created `QA-E1 Workflow` (0ef0556b-e69c-48ce-be0b-cdd3a1247a5d) under QA-B1 Regulator; 1 step stored with JSON actions; added the Approve step action through Edit Steps; both still there after reload. Publish not run (notifications, see N2). |
| B volatility | Applied; **1 of 3 PASS** | `fp_regulator_positions` 200. `correspondence_thread_feed` → missing column, `entity360_timeline` → blocked DELETE (B2, approval needed). |
| C employee notice | **PASS** for the portal notice | No `entity.*_user_created` events for 4 QA employees. **Defect N1:** a separate `user.role_changed` event emailed 3 real Super Admins (12 emails). |
| D4 form preview | **PASS (unit)** | `/preview/:versionId` now validates required/conditional fields; uploads are checked but not sent; test `formPreviewValidation.test.tsx`. Not browser-checked. |
| E QA identities | Created through the UI | qa-e1-analyst (Licensing Analyst), qa-e1-officer (Licensing Officer), qa-e1-supervisor (Executive Supervisor), qa-e1-approver (Approver/Decision-Maker), all @yopmail.com; forced password change verified for analyst and supervisor. |
| Role access (all 4 QA roles) | PASS (route-level) | All 4 denied /admin/users and /admin/regulators. /workflows open only to the officer (has workflow view). Returns queue open only to the approver. Correspondence denied to all 4. Dashboard, applications, licences and complaints open to all. /admin/fee-management is not a real route (page never renders), so no result. |
| QA-B1 Regulator | Reactivated for QA testing | It now appears in the header regulator list; retire it again after testing. |
