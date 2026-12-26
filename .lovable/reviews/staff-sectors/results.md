# Case results - isolated draft, 24 Dec 2026

Kept apart from the historical workbook results and from any main-app verification. PASS means every criterion was shown on screen, read back and its refusals checked in this draft.

## Functional scenarios: 28 PASS of 28 recorded

| Case | Result | Evidence | Note |
|---|---|---|---|
| S1 | PASS | evidence/S01.png |  |
| S2 | PASS | evidence/S02.png |  |
| S3 | PASS | evidence/S03.png | three sectors kept |
| S4 | PASS | evidence/S06.png |  |
| S5 | PASS | evidence/S06.png |  |
| S6 | PASS | evidence/S06.png | three officers under Banking |
| S7 | PASS | evidence/S07-confirm.png | Insurance only |
| S8 | PASS | evidence/S08.png |  |
| S9 | PASS | checkpoint-2026-12-24.md, staff_sector_responsibilities.sql | duplicate refused |
| S10 | PASS | cases/S10-S11-S12-S28.txt, evidence/S10-*.png | current, planned, future-start, expired and ended responsibilities on screen and in access (some dates moved by hand); defect fixed: giving an expired responsibility again said saved but recorded nothing (0379) |
| S11 | PASS | cases/S10-S11-S12-S28.txt, evidence/S11-*.png | last responsibility removed on screen: no application, no licence case, page and address refused; not unrestricted |
| S12 | PASS | cases/S10-S11-S12-S28.txt, evidence/S12-*.png | read back after reload and by a second administrator after a new sign-in; every change in the activity log with its actor |
| S13 | PASS | evidence/T04-02-r*-submitted.png |  |
| S14 | PASS | evidence/assign-4-Avery.png, assign-5-Avery-first.png |  |
| S15 | PASS | evidence/T04-04-A-officer-approved.png, S15-C-approves-5.png | Officers A and C each approved a Banking application |
| S16 | PASS | evidence/S16-A-approves-3.png | Real Estate |
| S17 | PASS | evidence/assign-5-Caleb-reassigned.png | applicant and record owner unchanged |
| S18 | PASS | checkpoint-2026-12-24.md | form, fee and workflow unchanged by reassignment |
| S19 | PASS | cases/T09-04-B.txt | quarterly return FIL-2026-000002-7553 filed, corrected and accepted at two levels |
| S20 | PASS | evidence/S20-finding.png, T13-02-A-*.png | examination and finding SF-PRU-2026-00001 |
| S21 | PASS | negatives-01-04-08.txt, supervision-access.txt |  |
| S22 | PASS | negatives-01-04-08.txt, T12-plan_neg.txt |  |
| S23 | PASS | negatives-01-04-08.txt | wrong approver refused |
| S24 | PASS | evidence/T04-05-A-approved-*.png, T12-p12-new.txt | separate officer and approver; separate plan preparer and approver |
| S25 | PASS | cases/S25.txt, evidence/S25-*.png | 120 server attempts by 12 people changed nothing; page refused on screen for 8 people; five invalid entries refused on screen with a clear message; defect fixed: an emptied responsibility at another regulator still opened its letters, complaints and receipts (0380) |
| S26 | PASS | cases/S26.txt, evidence/S26-*.png | two institution users and an applicant limited to their own records and refused 19 internal pages or records; read-only, licensing, finance and other-regulator staff refused institution filing pages, administration and records outside their work |
| S27 | PASS | supervision-access.txt, T12-plan_neg.txt | rechecked after 0345-0349 |
| S28 | PASS | cases/S10-S11-S12-S28.txt | 12 kinds of configuration, role permissions, ownership and other people's responsibilities identical before and after |

## Master regression: 63 PASS of 63 recorded

| Case | Result | Evidence | Note |
|---|---|---|---|
| T01-01-A | PASS | evidence/T01-01-A-assigned.png, T01-01-A-wrong-regulator.png | regulator and supervisor assigned to Laborie Savings Bank on screen; wrong regulator refused |
| T01-01-B | PASS | negatives-01-04-08.txt, evidence/T01-01-B.png | duplicate, empty and unauthorised changes refused; counts unchanged |
| T01-01-C | PASS | evidence/T03-06-overview-sup.png, T01-01-A-assigned.png | supervisor and regulator read back on the institution page after a new sign-in as the licensing supervisor |
| T01-05-A | PASS | evidence/T01-05-A-*.png | escalation after 4 hours to the Licensing Supervisor set on screen and published as version 5 |
| T01-05-B | PASS | negatives-01-04-08.txt | blank step refused; unauthorised changes refused |
| T01-05-C | PASS | evidence/T01-05-C-history.png | version 5 read back after a new sign-in; applications keep the version they started with |
| T02-05-A | PASS | evidence/T02-05-A-department.png | department saved and kept after reload; roles and responsibilities shown |
| T02-05-B | PASS | evidence/T02-05-B-protected.png | protected role refused |
| T02-05-C | PASS | evidence/T02-05-C-people-access.png | read back by the security administrator after a new sign-in |
| T03-01-A | PASS | evidence/T03-01-A-r4-*.png, T03-01-r4-approved.png | REG-2026-000004 returned, corrected, approved |
| T03-01-B | PASS | negatives-01-04-08.txt |  |
| T03-01-C | PASS | evidence/peek-sup-*.png, T04-05-registryentities.png | read back by the next reviewer after a new sign-in |
| T03-06-A | PASS | evidence/T03-06-A-*.png | licence, returns, examination, complaint and prudential rating opened from two institution pages, always the same institution |
| T03-06-B | PASS | negatives-01-04-08.txt | other institution, applicant and signed out refused |
| T03-06-C | PASS | evidence/T03-06-A-*.png | read back after new sign-ins by the examiner, returns supervisor and another regulator: only the areas each may read are offered |
| T04-01-A | PASS | evidence/T04-01-A-r1.png, T04-01-A-r1-reopened.png | correct form offered, draft with answer and file kept after reload |
| T04-01-B | PASS | negatives-01-04-08.txt |  |
| T04-01-C | PASS | evidence/T04-01-C-*.png | draft and XCD 1,500 fee read back after a new sign-in; the officer list does not show the unsent draft |
| T04-02-A | PASS | evidence/T04-02-r*-submitted.png |  |
| T04-02-B | PASS | negatives-01-04-08.txt | edit after submission, double submit, other applicant refused |
| T04-02-C | PASS | evidence/peek-a-*.png | read back by the officer after a new sign-in |
| T04-03-A | PASS | evidence/T04-03-A-*.png | APP-2026-000004 |
| T04-03-B | PASS | negatives-01-04-08.txt |  |
| T04-03-C | PASS | evidence/peek-a-*.png, T04-03-A-review-corrected.png |  |
| T04-04-A | PASS | evidence/T04-04-A-*.png | final approval refused while the Fit & Proper check was open, then completed; screening, committee, decision and determination by separate people; LIC-2026-000004 issued |
| T04-04-B | PASS | evidence/T04-04-B-refused-before-finance.png, negatives-01-04-08.txt | decision refused before Finance verification |
| T04-04-C | PASS | cases/T04-04-C.txt, evidence/T04-04-C-*.png | approved application, both approvals, the Fit & Proper result and licence LIC-2026-000004 read back after new sign-ins as decision authority, officer, licensing supervisor and applicant, and after reload; earlier refusals and the final approval are in the activity log |
| T04-05-A | PASS | evidence/T04-05-A-*.png, T04-05-registry*.png | sent back, approved, licence and condition seen in register, licence page and portal |
| T04-05-B | PASS | negatives-01-04-08.txt |  |
| T04-05-C | PASS | evidence/peek-h-marquis*.png, T04-05-A-condition-portal.png | read back in portal and register after a new sign-in |
| T05-01-B | PASS | cases/T05-01.txt, evidence/T05-01-B-*.png | 31 invalid or unauthorised attempts refused, nothing changed; valid case then started |
| T05-04-B | PASS | cases/T05-04-B.txt, evidence/T05-04-*.png | 61 invalid or unauthorised votes and decisions refused, nothing changed; a decision before the quorum was possible and is fixed (0363-0364); valid votes, decision and determination then taken on screen by separate people |
| T06-01-B | PASS | cases/T06-01-B.txt, evidence/T06-01-B-start.png | 28 unauthorised or out-of-state renewal attempts refused, nothing changed; valid renewal started on screen and approved. An officer of another sector could renew a licence - fixed (0366) |
| T07-07-A | PASS | evidence/T07-07-A-*.png | own licence and request page open; another institution's licence, page and return and 9 staff pages refused on screen; the server returns only the institution's own records |
| T08-01-B | PASS | negatives-01-04-08.txt, evidence/T08-01-B-*.png | fee-setting change repeated with the correct field: refused for Finance, applicant, officer and signed out |
| T09-03-B | PASS | cases/T09-03-B.txt, evidence/T09-03-B-*.png | blank forms, missing declaration, second submission, other institutions, applicant, returns officer of another regulator, read-only, licensing, Finance and signed out refused on FIL-2026-000002-7553; valid submission then made on screen; gap closed (0355, 0358) |
| T09-04-B | PASS | cases/T09-04-B.txt, evidence/T09-04-B-*.png | correction asked for, answered, unbalanced figures blocked, resubmitted as v2, approved at both levels on screen; 24 unauthorised or out-of-order attempts refused; accepted answers cannot change |
| T10-02-B | PASS | cases/T10-02-B.txt, evidence/T10-02-B-*.png | 37 invalid or unauthorised attempts refused; valid assessment saved and submitted on screen. Fixed: period could end before it started (0367); an officer limited to one sector could assess another sector's institution (0368). Low, not fixed: the server accepts a free-text overall rating while drafting |
| T12-01-A | PASS | cases/T12-p12-new.txt, T12-01-*.png | SP-2026-00010 built from the published ratings, officers assigned, approved by a second supervisor and started |
| T12-01-B | PASS | cases/T12-p12-new.txt, T12-01-*.png, T12-plan_neg.txt | empty and incomplete plan refused; own approval, read-only, other regulator (3), other sector and signed out refused; plan unchanged |
| T12-01-C | PASS | cases/T12-p12-new.txt, T12-01-*.png | read back by the next supervisor and in the schedule views; SP-2026-00001 is defect evidence, not counted |
| T12-04-A | PASS | cases/T12-p12-chg.txt, T12-04-changes.png | reassigned, deferred, scope changed, each decided by a different officer |
| T12-04-B | PASS | cases/T12-p12-chg.txt, T12-04-changes.png | short reason, no officer, date outside the plan, own change, reject without reason, other regulator, signed out refused |
| T12-04-C | PASS | cases/T12-p12-chg.txt, T12-04-changes.png | revisions and workload read back after a new sign-in |
| T13-02-A | PASS | evidence/T13-02-A-*.png | EXM-2026-00002 from SP-2026-00010: team, scope approved by another officer, requests with due dates, institution reply, fieldwork, workpaper reviewed by another officer; conflicted reviewer refused; items in My Work |
| T13-02-B | PASS | cases/T13-02-refusals.txt, evidence/T13-02-B-other.png | 10 people and signed out refused; duplicate, second lead, unknown role, institution user, other regulator's officer and skipped stage refused; nothing changed |
| T13-02-C | PASS | evidence/T13-02-C-*.png | read back by two supervisors after a new sign-in; institution document opened |
| T14-04-B | PASS | evidence/T14-04-B-closure-not-offered.png, cases/T14-04-B.txt | closure not offered with reasons shown; own and other attempts refused; valid path: owner assigned, sent for review, issued by a second officer |
| T15-04-B | PASS | cases/T15-04-B_C-01_C-03.txt, evidence/T15-04-B-assigned.png | investigation opened and assigned on screen; 28 unauthorised attempts and 5 invalid ones refused, nothing changed; existing gap closed (0354) |
| T15-06-B | PASS | cases/T15-06-B.txt, evidence/T15-06-B-*.png | 18 decision attempts, 5 representation attempts and direct writes refused; the referring officer refused; valid decision then taken by an independent decision maker |
| T16-05-C | PASS | cases/T16-05-C-final.txt, cases/T16-05-C-notices.txt, evidence/T16-05-C-final-*.png | fresh letter COR-2026-000003: warning, breach, owner, queue and history agree after new sign-ins; only the institution's regulator told, once; other regulators refused (0371-0374). Deadline moved by hand. Low: supervisors told of a breach hold no right to open the letters page |
| T17-03-A | PASS | cases/T17-03-A.txt, evidence/T17-03-A-*.png | document officer finds, opens and downloads the documents of its regulator; another regulator's document officer finds none and is refused page, file and download; officers without the register right, institutions and applicants refused the page. Fixed: the register showed unlinked entries to every regulator (0375) |
| T18-01-C | PASS | cases/T18-01-C.txt, evidence/T18-01-C-*.png | figures equal the records each of four people can read, same after reload and new sign-ins; executive figures agree. Fixed: the overdue and on-time tiles opened a list that did not narrow. Low: the reports overview counts pending without in-progress |
| T18-02-B | PASS | cases/T18-02-B.txt, evidence/T18-02-B-*.png | invalid sources and dates, six people without the right and four without the save right refused, nothing saved; every person gets only the rows they may read; valid report then generated on screen |
| T19-01-A | PASS | cases/T19-01.txt, evidence/T19-01-*.png | finding claimed, delegated and an officer's plan item passed on and returned by the supervisor; examination, plan, request, finding and application items in one list with owner and due date; links to plans and requests repaired |
| T19-01-B | PASS | cases/T19-01.txt, evidence/T19-01-*.png | 21 invalid or unauthorised attempts refused on the server; no assignment changed |
| T19-01-C | PASS | cases/T19-01.txt, evidence/T19-01-*.png | next supervisor sees and opens the item after a new sign-in and reload; each change in the audit log |
| T19-02-A | PASS | evidence/T19-02-sendback.png, negatives-01-04-08.txt | officer cannot take the final decision |
| T19-02-B | PASS | negatives-01-04-08.txt |  |
| T19-02-C | PASS | evidence/peek-a-*.png | each step's approver read back |
| T19-04-A | PASS | cases/T19-04.txt, evidence/T19-04-*.png | profile change recorded with actor, time, earlier and new value; refused page in Security Events; log exported with a reason and downloaded |
| T19-04-B | PASS | cases/T19-04-refusals.txt, cases/T19-04.txt | entries and security events cannot be changed, removed or invented by six people; pages and exports refused. Fixed: staff of any regulator could read activity about Fit & Proper, returns, notices and people (0377-0378); the export service accepted a missing reason |
| T19-04-C | PASS | cases/T19-04.txt, evidence/T19-04-*.png | change, refusal and export read back by the security administrator and the super administrator after new sign-ins and agree with the stored records |

## Supplementary: 5 PASS of 6 recorded

| Case | Result | Evidence | Note |
|---|---|---|---|
| C-01 | PASS | cases/T15-04-B_C-01_C-03.txt, evidence/C-01-*.png | complaint of one regulator not listed, read or changed by another regulator, read-only staff, applicants or institutions |
| C-03 | PASS | cases/T15-04-B_C-01_C-03.txt, evidence/C-03-work-items.png | work items created, changed and given only inside the complaint's regulator; existing gap closed (0354) |
| D-08 | PASS | cases/D-08.txt, cases/T17-03-A.txt | 16 people against 8 documents: list, page, rows, versions, download command and file agree with each person's reach; unknown record types opened by nobody (0371). Fixed: any staff reader could rewrite a register entry directly (0376) |
| E-04 | INCOMPLETE | cases/E-04.txt, evidence/E-04-*.png | automatic timing cannot be demonstrated in this draft: it has no scheduled jobs. escalation job checked with a deadline moved by hand; automatic timing NOT verified. the scheduled job itself found the overdue step and told the responsible regulator's supervisor only; other regulator, officer without the role and applicant told nothing; second and third runs sent nothing. The deadline was moved back by hand. The general tier 1 notice reaches every supervisor of the regulator with the application right (known DEF-E3-306) |
| R-03 | PASS | cases/T05-01.txt | another regulator, returns, Finance and institution users read no person, case or link; personal details need the Fit & Proper right (0361) |
| W-01 | PASS | cases/T19-01.txt, evidence/T19-01-*.png | reassignment only to someone whose regulators and institutions cover the work |

## Background access: 3 PASS of 3 recorded

| Case | Result | Evidence | Note |
|---|---|---|---|
| B1 | PASS | background-access-final.txt | preview-decision-documents: right officer allowed, ended, other sector, other regulator, read-only, Finance and signed out refused |
| B2 | PASS | background-access-final.txt | add-application-remark: same people; only the responsible officer's remark was saved |
| B3 | PASS | background-access-final.txt | approve-pre-licensee, with sufficiency, acknowledgement and workflow services: other regulator, ended and signed out refused; an undecided application cannot be provisioned |

## Policy governance (T01-04, outside the 63): 2 PASS of 3 recorded

| Case | Result | Evidence | Note |
|---|---|---|---|
| T01-04-A | PARTIAL | cases/T01-04.txt | no simulate step on any non-AML policy with approval and retirement |
| T01-04-B | PASS | cases/T01-04.txt |  |
| T01-04-C | PASS | cases/T01-04.txt, evidence/T01-04-C-register.png |  |
