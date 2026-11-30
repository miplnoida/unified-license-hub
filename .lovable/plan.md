# Functional Execution — Batch E1

## Approved, execute now
1. A — apply the reviewed workflow-create SQL from `workflow-create-fix-approval.md` exactly; retest by creating "QA-E1 Workflow" with one step in the browser, edit the step, read it back. Publishing is not attempted until notification behaviour on publish is checked.
2. B — first read the current definition, owner, SECURITY DEFINER flag, search_path and grants of `correspondence_thread_feed`, `entity360_timeline`, `fp_regulator_positions`; if they match the review, apply VOLATILE only; retest the Communications feed, Entity 360 timeline and F&P positions in the browser.
3. C — edge function: skip the licensee "Portal access granted" notice for employees; deploy; confirm with a QA employee that no notification or email row is created.
4. D4 — form preview runs required/conditional validation; add a focused test.
5. E — QA identities on yopmail-style non-deliverable addresses, created through normal UI after C: QA applicant/licensee, QA licensing officer, QA reviewer (supervisor), QA approver, using the roles the live workflows actually route to. Before each creation, check notification config so no email reaches real users; Super Admin notice stays suppressed by C.

## Parallel browser testing (no approval needed)
Super-admin and, once E exists, role-based journeys with QA-labelled records for Prudential, Planning, Examinations, Findings, Complaints (not appeals), Documents and Reports: create/edit/submit/approve/reject/return, search/filter/export, validations, persistence after reload, audit rows read back. Results go into `functional-tracker.md` mapped to workbook IDs. Narrow frontend defects are fixed straight away and retested.

## Prepare for approval (no execution)
- D1 — read fee-rule semantics (precedence, applicability, currency, effective dates), list existing active rules, show the defect with a QA rule, and write the exact change. No real charges change.
- D3 — duplicate-rule semantics plus a narrowly scoped fix.
- One combined pack with the previously prepared exact SQL for correction save, Returns writes, appeal event logging and report register reads.
- A separate pack for public register access and application visibility, with security implications.
- D2 stays on hold.

## Reporting after each batch
Passed, failed, fixed and retested, blocked, remaining, QA record IDs with the role used, and approvals still needed.

## Constraints
SEC-01 and every other hold preserved; AML-CLOSE-08 frozen; existing records are not modified; no publishing; the shared database means A/B/C take effect on both environments immediately.
