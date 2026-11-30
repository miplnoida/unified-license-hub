# Phase 0 — Baseline, Consolidated Approval Request, Execution Sequence

## 1. Baseline
- Repository HEAD: `05c3171c6`. Last full regression: `cde0e18d2` (2,016/2,020; same 4 historical permission-catalogue failures). Published-site SHA is not readable from here — unverified.
- Workbook `OLRAS_Master_Certification.xlsx`: 19 modules, 123 features, 369 test cases, 26 journeys, 24 known gaps (G01–G24).
- Reusable evidence (meets protocol: real browser, persisted, read back): Batch 1 writes for Master Configuration, Regulators, Fees, Roles, Form Builder draft; earlier Rodney Bay application -> licence `LIC-2026-000166`; return filing `FIL-2026-000001-b43a` reviewed/accepted by distinct roles; AI briefing insight `809d4ec3`. Everything else in `functional-tracker.md` is page-load or read-only evidence = untested.
- No ordinary-role session exists yet, so no permission test case can pass anywhere.

## 2. Module status (19)
| # | Module | Status |
|---|---|---|
| 01 | Configuration & master data | Verified (create/edit/retire); fee-rule consumption defect (D1) |
| 02 | Identity, access & organisation | Blocked — employee notice (C), OTP/letter provisioning (G06) |
| 03 | Registration & Entity 360 | Untested writes; Entity 360 timeline broken (B); lead regulator blank (G16) |
| 04 | Pre-licensing & new licence | Partial — happy path verified once; correction save on hold (G01) |
| 05 | Fit & Proper | Partial — committee vote verified; positions view broken (B) |
| 06 | Licence lifecycle & post-licensing | Untested — renewal/suspension/surrender/expiry (G21), key-person/primary change (G07) |
| 07 | Licensee portal & public | Partial — public register search fails signed-out (held); app visibility hold (G19) |
| 08 | Fees, payments & reconciliation | Defect — fee rules and late-fee structures not used (D1, D2) |
| 09 | Returns | Blocked — validation/due-date/form-data/comment/request writes (held G08/G09) |
| 10 | Prudential supervision | Untested writes |
| 11 | AML/CFT | Frozen (AML-CLOSE-08) — excluded |
| 12 | Planning & thematic | Untested writes |
| 13 | Examination & inspection | Untested writes |
| 14 | Findings & remediation | Untested writes |
| 15 | Complaints, investigations, enforcement | Untested; duplicate rules not used (D3); appeal event write held (G10) |
| 16 | Correspondence, notifications, SLA | Blocked — thread feed broken (B); SMTP unverified (G18) |
| 17 | Documents & evidence | Partial — scanner queue unproven (G05) |
| 18 | Dashboards & reports | Partial — 2 registers held (G12); scheduled-report scope (G13) |
| 19 | Workflow & platform ops | Blocked — workflow creation fails for everyone (A) |

No module can be declared complete today.

## 3. Configuration actually consumed? (new findings, read-only)
| Configuration | Consumed by business process? |
|---|---|
| Fee configurations | Yes (7 database functions) |
| Fee rules (`fee_rules`) | **No** — only read/written by the Fee Management screen; no calculation reads them (D1) |
| Late-fee structures/tiers | **No** — screen only; no function or job applies them to late filings (D2) |
| Workflow rules / steps | Yes, but creation is broken (A) |
| Returns validation rules | Yes (returns validation + prudential evaluation) — save blocked by hold |
| Conduct alert thresholds | Yes (complaint triage function) — untested |
| Complaint triage / intake rules | Yes (4 functions) — untested |
| Complaint escalation rules | Yes (6 functions) — untested |
| Complaint duplicate rules | **No** — candidate generator uses scoring config only; rules panel is decorative (D3) |
| Correspondence routing rules | Yes (6 functions) — untested |
| RFI auto-rules | Yes (3 functions) — untested |
| Notification event config | Yes (dispatch/digest/retry) — delivery unverified |
| Risk methodologies | AML frozen; prudential untested |

## 4. Confirmed defects
- A (High): workflow creation casts to a removed type — all new workflows fail.
- B (High): three read functions create temp tables while declared read-only — Communications feed, Entity 360 timeline, F&P positions fail.
- C (High): employee creation sends the licensee "Portal access granted" email to the employee and every Super Admin.
- D1 (High): fee rules save but never affect any charge.
- D2 (Medium): late-fee structures save but are never applied.
- D3 (Medium): duplicate detection rules save but are ignored.
- D4 (Low): form preview does not run required/conditional rules (code fix, no DB).

## 5. Consolidated approval request
Shared database: Lovable preview and the test server use the same database, so every DB item below takes effect on **both at the moment it runs**. Function deploys also serve both.

| Item | Exact change | Impact (both environments) | Security | Rollback | Acceptance test |
|---|---|---|---|---|---|
| A | Replace `::workflow_action_type[]` cast with JSONB in `create_approval_workflow_with_steps` (SQL in `workflow-create-fix-approval.md`) | Workflow creation starts working; 16 existing workflows unchanged | None — same function owner/grants | Restore previous body (in doc) | Create QA workflow with 1 step, publish version, read back |
| B | `ALTER FUNCTION ... VOLATILE` for `correspondence_thread_feed`, `entity360_timeline`, `fp_regulator_positions` | Three screens load; no data change | None | Set back to STABLE | Open each screen, data shown, no error |
| C | Edge function: skip licensee portal notice when user type is employee; deploy | Employee creation sends no licensee email; licensee provisioning unchanged | Fewer emails; no access change | Redeploy previous version | Create QA employee, confirm no notification row/email |
| D1 | Make fee resolution apply active `fee_rules` (server function change + migration) | **Changes what applicants are charged** on both environments for any active rule | Server-side only | Restore previous function | QA fee rule changes QA application fee; live services unchanged (no active rule on them — verify first) |
| D2 | Apply late-fee structures when a return is submitted after due date | **New penalties on late filings** in both environments | Server-side | Disable trigger/function | Late QA filing gets tiered fee; on-time none |
| D3 | Candidate generator honours enabled duplicate rules/weights | Changes duplicate suggestions | None | Restore function | Disable a rule, regenerate, scores change |
| E | Create one QA ordinary-officer account (after C) + QA role assignment via UI | One extra user on both environments | Limited QA role, retired after | Deactivate account | Allowed/denied actions per role matrix |
| D4 | Frontend: run validation in preview | Preview only | None | Revert commit | Required field blocks preview submit |

Still held, unchanged unless you release them separately: correction save (G01), report register reads (G12), Returns writes (G08/G09/G10), SEC-01 A/B/C, public register access, application visibility. AML-CLOSE-08 freeze untouched.

## 6. Execution sequence (today -> 1 Dec 16:00 IST)
1. Immediately, no approval needed: browser write journeys as super admin with QA records for modules 10, 12, 13, 14, 15 (except appeals), 17, 18; D4 code fix; prove D1–D3 with QA records.
2. On approval of A+B+C (fast, low risk): retest 19 workflow, 16 correspondence, 03 Entity 360, 05 F&P; create QA officer (E) and run ordinary-role tests across all modules.
3. On approval of D1–D3: implement, retest fees/late fees/duplicates with QA data.
4. If holds are released: 04 correction save, 09 returns, 18 registers, 07 public register.
5. Cross-module journeys (26) after step 2; final full regression and workbook-mapped report.

Remaining for certification even after all approvals: SMTP delivery evidence (G18), scanner release proof (G05), published-site smoke test, and AML module (frozen).
