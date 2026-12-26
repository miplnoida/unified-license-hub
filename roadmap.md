# ACTIVE CHECKPOINT (26 Dec 2026, 12:25 UTC — deep scan read, three high findings closed)
# - owner approved 26 Dec 2026, 10:54 UTC (plan: .lovable/plan/resume-the-approved-release-work-2026-12-26.md)
Resume from the first unticked line. No new assessment or plan. Not published. AML/CFT freeze, 19 held notices and the backup folder stay as they are.
Last full tests: 3,714/3,714 (11:26 UTC), before the AML/CFT portfolio correction; re-running now after the security corrections.

## Deep scan, finished 11:50 UTC (corrects the earlier "31 findings, 3 high" reading)
agent_security_v2: 37 findings — 6 error, 31 warn. lov_pgscan: 6 (3 warn, 3 info). supply_chain: 0. app_mcp / app_mcp_deep: 0.
The six error-level findings and where each stands:
- [x] Any signed-in user can bypass a required password change — 0428: the application list now refuses an account that has not saved its new password. Verified: refused for one such account, still reads for one that does not need to change.
- [x] Any signed-in complainant can read internal review comments — 0429: comments now have their own read rule that leaves the filer's branch out. Verified: refused for a person without the review permission.
- [x] Complaints officers can change jurisdiction decisions — 0430: a direct write carrying a decision needs the decide jurisdiction permission. Verified: refused for an officer who may edit but not decide.
- [~] Users with user-list access can see staff in other regulators — list-web-users now scopes a staff account by the regulator it names. Partial: 67 of 76 staff accounts name no regulator, so they stay visible until those are assigned.
- [ ] Any signed-in user with returns access can see workflow rules — NOT changed. `can_read_approval_config` is the read rule for ten tables, and the workflow engine, application detail, return workflow resolver, SLA screens and delegation banner all read through it. Narrowing it here would break ordinary staff screens; it needs a designed split between "read the workflow definition" and "read the workflow state of a record I can already read".
- [ ] Staff can send custom remarks in notification emails — owner decision, unchanged: an officer's free-text remark goes into the email a recipient receives.

# ACTIVE CHECKPOINT (26 Dec 2026, 11:50 UTC — guide complete, fresh deep scan in)
# - owner approved 26 Dec 2026, 10:54 UTC (plan: .lovable/plan/resume-the-approved-release-work-2026-12-26.md)
Resume from the first unticked line. No new assessment or plan. Not published. AML/CFT freeze, 19 held notices and the backup folder stay as they are.
Last full tests: 3,714/3,714 (11:26 UTC), before the AML/CFT portfolio correction.
- [x] R1 Sign-in and recovery: a) reset link sets a password only, server-enforced; b) staff never know a working starting password; c) unlock only after the password is saved; d) honest "signed out" state; e) sessions made around the app's sign-in get no access (13/13); f) test-account matrix.
- [x] R2 Compatibility with the published version: staff and company sign-in, reload, and the required password change all checked on the published site.
- [x] R3 Production package: candidate rebuilt, rehearsed twice on an empty private database (FSRA only, and all four optional packages), structure comparison 0 unexplained differences, storage buckets and rules and the sign-up record step included, setup guide and evidence committed. Remaining: the approved-record transfer process.
- [x] R4 (0427, evidence in aml-proposal/) AML/CFT portfolio + outcome-totals correction APPROVED 11:22 UTC (that correction only): applied, verified accounts before/after, exports and totals, evidence saved.
- [ ] R4b Same AML/CFT fault in the monitoring register and due list: measure, prepare, ask the owner.
- [ ] R5 Speed: five-user list timings measured (worst 186 ms, evidence committed). Defects: Fit & Proper deadlock, unknown-origin notices, then other confirmed open ones. Journeys: payment with institution creation, annual plan, registration.
- [ ] R6 Code style (333 new typing shortcuts over 144 files; root cause is out-of-date generated database types), full tests re-run after the AML/CFT change, every GitHub check step locally, database checks. Fresh scans: quick 6 findings (all signed-in-only master lists, left as decided), deep 31 findings (3 high).
- [x] R7 Monday's guide: all 369 cases written, 0 format problems, Word book built (387 pages) with sample values and the sample-file pack.
- [x] R7b Emailed code tests: QA inbox authorised — anisha.k@mishainfotech.com, Anisha reads codes out.
- [ ] R8 Updated certification workbook. End of day: commit everything, exact remaining list, results, blockers, next step, measured estimate.

# Finish development and security - 26 Dec 2026 (approved plan 07:35 UTC; second brief 08:08 UTC)
Not published. No held notice is emailed. AML/CFT freeze stays.
- [x] 1a. Scheduled jobs: 10 repaired, 3 replaced by newer jobs; 21 missed notices held (list in Files: OLRAS_Held_Notices_Review_2026-12-26.xlsx). 19 of them have nobody to receive them: no active supervisor covers Saint Lucia FSRA complaints.
- [ ] 1b. Payment verification and institution creation: code corrected and unit-tested; on-screen journey outstanding.
- [x] 1c. Annual plan page, inspections, Conduct registers, AI governance, licence lists, Registration Officer dashboard open for their staff.
- [ ] 1c-2. Actually create an annual plan on screen; published registration page checked against the new email rule.
- [x] 2a-2e. AML/CFT labels, neutral registration answer, lockout safeguards, sealed passwords (60 checks), set-up emails limited and recorded.
- [ ] 2d-2. Direct sign-in address: closed for every account that signs in once or is created now; accounts not signed in since 26 Dec still open until then. Supported extra: platform CAPTCHA (Turnstile/hCaptcha), needs the owner's provider account. Independent assessment still required. Public sign-up is switched off at publish time.
- [x] 2f. Deep scan (31 findings): fixed except aml_assessments link rule (AML freeze, with 2g); inactive reference values stay readable so old records show their names; set-up email recipients are by owner decision.
- [ ] 2f-2. Fresh scans after the corrections.
- [ ] 2g. AML/CFT portfolio correction prepared separately for owner approval.
- [x] 3a. Packages 135 -> 12 advisories, none critical.
- [ ] 3b. Lint: small rules corrected; 195 typing replacements made in a copy, to be brought in and checked.
- [ ] 3c. Page check of every menu screen per login: about 400 of 1,361 pages finished cleanly; the database slows down with five users at once (performance item T19-07).
- [ ] 4. Open defects across 19 modules (register is out of date: 70 listed), cross-module journeys.
- [ ] 5. Production package (production/): structure installs on an empty database. Next: Saint Lucia FSRA master data; Apex, International Bank Regulators, ABC and FSC as separate inactive packages; exclude QA/demo regulators and the sectors RT- Information Technology, International Peace place, Internation Services (development data untouched); platform settings, jobs off, checks, comparison, transfer process, setup guide.
- [ ] 6. Manual testing guide, all 369 cases, highest-risk modules and integrated journeys first.
- [ ] 7. Third brief (09:01 UTC): 7a eligible complaint supervisors list and steps (assign nobody); 7b `database_export_08_12_26` metadata review; 7c sign-in bypass P0; 7d speed P0 with evidence; 7e on-screen checks (payment, annual plan, registration, supervision loop); 7f fresh quick and deep scans; 7g remaining 12 advisories; 7h successful GitHub check run.

# Final main configuration and production readiness — 2026-12-26
- [x] Approved final brief read; current main 455c0f927 and supported migration inspection confirms 408/408 applied, consistent.
- [ ] Administrator configuration: Rohit confirmed personal sign-in at 05:47 UTC, but available session still identifies Anisha; do not impersonate or bypass. Provide exact supported screen actions until Rohit's session is actually available.
- [x] Exact restricted roles checked (8/12 permissions, no active holders); existing Aarti/Anisha roles, IBR responsibility and duties preserved.
- [x] Four applications retain Officer Review; existing Finance/payment and workflow-stage configuration read only.
- [x] Corrected obsolete test setup/assertions; 28/28 focused checks pass; executive navigation module aligned with its unchanged route gate.
- [x] Main browser: blank profile passwords show individual errors without credential changes.
- [x] Final suite 3661/3671 PASS, 10 FAIL (2 frozen AML, 5 RBAC coverage, 3 catalogue); failures preserved. Classified obsolete assertions vs unresolved authority gaps; v26 validated (207 formulas, zero errors, 369 unique cases) and report saved to Files.
- [ ] T01-04-A: non-AML simulation journey not demonstrated; retain Partial. Restore B/C only from exact saved evidence with isolated-draft provenance.
- [ ] Backup certification: needs newest backup metadata and authorised separate restore database; never restore main.
- [ ] Performance certification: approved isolated environment needed; no repeated 20-session main test.
- [ ] E-04: actual scheduler/QA deadline evidence needed; no backdating or manual dispatch.
- [ ] Frozen AML portfolio visibility: read-only diagnosis and smallest proposal only; separate owner correction approval required.
- [ ] Final NO-GO until administrator scope, independent approval, business prerequisites and mandatory verification are complete. No publication or deployment.

# Licensing responsibilities and draft acceptance — 2026-12-26 (approved plan)
- [x] Saved on screen as Rohit: Apex LEAD Education & Training, International Bank Regulators LEAD International Banks, Anisha's three International Bank Regulators sectors. Enforcement off; nothing else changed.
- [x] Read-only staff impact assessment and results document. Draft verdict: HOLD.
- [ ] HOLD: Anisha and Aarti's Saint Lucia and Apex entries, until responsibilities are limited to their own area of work (correction belongs in the Multi Sector Multi Regulator draft).
- [x] Owner selected Aarti Saraswat as Licensing Officer for Apex and Saint Lucia, and Anisha Thakur as Real Estate final approver (2026-12-26).
- [x] Read-only role comparison: Aarti holds Licensing Analyst; Anisha holds Licensing Supervisor. Standard Licensing Officer adds complaint uploads, enforcement referral, prudential/supervisory powers; canonical Approver/Decision-Maker adds returns approval and licence appeals. No role assigned; no permissions or workflows changed.
- [ ] HOLD: apply selected officer designations only when function-specific scope and unrelated-role powers are resolved with explicit approval; do not use the similarly named alternate Approver role as an unapproved substitute.
- [ ] Repeat the impact assessment on the corrected draft, then give the final verdict.

# Function-specific responsibility correction (26 Dec 2026) - HOLD
- [x] Updated from latest main through supported draft reconciliation; completed configuration and prior development retained.
- [x] Corrected function-blind access; preserved home-regulator, explicit cross-functional and existing AML/CFT paths. Eight additive correction migrations, 0396–0403.
- [x] Inspected exact workflow eligibility and prepared two licensing-only permission proposals; no standard role or real-account grant changed.
- [x] Final affected database tests: function isolation, supporting records, initial/update assignees, AML correspondence compatibility, record boundaries, final approval and renewal exception pass.
- [x] Focused app tests 24/24; browser preserves licensing queue and legitimate home-regulator complaints; build/typecheck clean.
- [x] Populated replay and split rollback trials preserve 11 record/configuration/permission/history populations. Main's 331 migrations/snapshots exact; 73 draft additions recorded.
- [x] Full suite: 3,648/3,665 pass, same 17 saved baseline failures; final independent review confirms identified scope gaps closed. Unaffected failures remain disclosed, not fixed here.
- [x] Read-only live staff review: both approved mandates and Anisha's three IBR sectors retained; 19 real applications have proposed record coverage, not certified stage eligibility.
- [x] Owner approved (26 Dec): both exact permission proposals (no real grants) and an eligibility-list-only change to the Real Estate Licence Approval Workflow.
- [x] (0404) Recorded both restricted roles and added each to its Real Estate stage; stage authority enforced on the server, including direct requests.
- [x] Synthetic-account verification (two on-screen journeys, direct requests, 23-check permanent test, undo rehearsed): officer never gives final approval, approver never approves own work, regulator/sector/function isolation, standard roles unchanged.
- [x] Reported equivalent eligibility needs in the other Saint Lucia/Apex licensing workflows for approval; change none.
- [x] (0405) Owner approved (26 Dec): operations role at the officer stage of two Apex and four Saint Lucia workflows only; all six tested (133 checks, on screen and direct); undo rehearsed; real grants stay on HOLD.
- [x] Proposed (not activated) approval workflows for Apex Education & Training and International Bank Regulators AI Investment; entry of APP-2026-002027/002033/002041/002045 trialled without resubmission or second payment (.lovable/reviews/workflow-proposals).
- [x] (0406) Owner approved both workflows (26 Dec); recorded here, the four submitted applications join stage 1 on acceptance; 60 server checks, 23 on-screen/direct checks, undo rehearsed. Record: .lovable/reviews/workflow-proposals/proposal.md.
- [x] Owner chose Aarti as AI Investment stage-1 officer; scope tested with a synthetic officer.
- [ ] Configuration gap, waits on business confirmation: AI Investment fee (none exists in the app). Never treat it as "no fee", invent an amount, or charge APP-2026-002041/002045 retrospectively.
- [ ] Waits on the regulator: Fit & Proper declaration for Education & Training and AI Investment (question skipped; left undeclared, so final approval stays refused).
- [ ] Before acceptance: check for further submitted applications without a workflow in these two sectors; only the four are attached.
- [ ] Administrator (HOLD): Aarti's entry for AI Investment at International Bank Regulators, with her other planned entries.
- [ ] Administrator: remaining Saint Lucia/Apex responsibilities and approved real-account grants, then read-only verification and independent stage journey.
- [x] Final verdict 26 Dec: SAFE TO ACCEPT (enhancement). Waits on the owner to accept; then the administrator steps in .lovable/reviews/real-estate/administrator-steps.md. Publishing still waits on the AML/CFT portfolio report decision. Three open appeals stay with Super Administrators.
- [x] (0407) Owner request 26 Dec: Real Estate explicitly authorised under Apex for licensing only, sector master still without a regulator; checked on the server for every save routine. 81 server checks, 4 screen tests, administrator steps and both stages trialled on screen; undo rehearsed; independent review closed (one form issue fixed).
- [x] Owner chose ten active Saint Lucia sectors for Aarti (26 Dec), recorded as separate sectors.
- [x] Checked 26 Dec: no further submitted application without a workflow in the two new sectors; the four are attached on acceptance.
- Never accept, merge into the app, publish, deploy, send emails, repeat completed duties or alter ownership/fees/forms/standard roles/AML settings automatically.

# Mandatory pre-acceptance gates (24 Dec 2026, approved plan) - HOLD
- [x] Gates 1-2: app changes 0324-0330 and draft 0331-0393 applied together; structure compared with the live app, nothing lost
- [x] Gate 3/8: rollback rehearsed (1,489 rules, 971 triggers, 60 views, 190 routines identical to the live app); backfill checked on the live app's 29 + this draft's 15 responsibilities; data and history unchanged
- [x] Gate 4: renewal (and its exception), suspension, reinstatement, revocation, final approval, post-licence
- [x] Gate 5: regulator isolation, sectors, legitimate officers, independent approval
- [x] Gate 6: AML/CFT officer list for plan activities restored (0394)
- [ ] Gate 7: full app + database tests, build, typecheck, independent review
- [x] Gate 10: no test accounts or records can reach the app
- [x] Employee Management help text for "Not assigned"
- [x] Trialled here on screen: Anisha (keeps International Bank Regulators) and Aarti both cover Saint Lucia; proposed assignments given for review
- [ ] Waits on owner: review the assignments, then an administrator records them in the live app
- [ ] Waits on owner: High defect in the live app - AML/CFT portfolio report lists every regulator's institutions (freeze)
- [ ] Final SAFE TO ACCEPT / HOLD with staff impact script
- Deferred until after acceptance: workbook, 100-case report

# Staff-sector final closure (24 Dec 2026) - HOLD
- [x] Section 1: scenarios 10, 25, 26, conduct digest, supervision and authority tests, tests for 0367-0383. 99 of 100 PASS; E-04 INCOMPLETE (this draft has no scheduled jobs)
- [x] 0384-0386: message history, outside users and applicants keep to their own records
- [x] Section 2 code reconciliation: main 0000–0330 byte-exact, draft 0331–0393; licence timeline/scope and shared screens combined; 24 focused tests + two QA browser checks pass
- [ ] Section 2 runtime gate: seven main migrations absent from this draft's applied history; final combined licence/no-fee/renewal checks await safe supported history reconciliation (no history rewrite)
- [ ] Renewal-application exception battery (needs the app's 0325)
- [ ] Section 3: independent review, full suites, rehearsals, AML/CFT comparison, staff impact script, example records
- [ ] Section 4: workbook, tracker, defects, one final report

# Reviewing-officer assignment — 2026-12-24
- [x] Add authorised staff assignment on application detail using the existing governed command; preserve company identity and workflow.
- [x] 29 focused tests pass; permission hiding, assignment cache refresh and refusals tested. Primary User browser checked before/after reload; server refusal confirmed with an empty-ID-list probe.
- [ ] Live staff saving/persisted owner verification waits on a staff preview sign-in; user skipped this on 2026-12-24. No existing request changed.

# Final 49-case run — 2026-12-22 (approved plan: reconcile workbook, then Modules 16, 17, 01, T02-06-B, T15-03-B, 19)
- [x] Workbook v17 reconciled from saved evidence (33 rows restored, none rerun): 320 PASS of 369 = 213 main-recorded + 107 isolated-draft; 49 remaining. AML freeze unchanged.
- [x] Module 16 - 18 of 18 PASS (23 Dec). Workbook v18: 333 PASS of 369 (226 main, 107 isolated draft), 36 remaining. Delivery/bounce evidence is simulated; real provider confirmations not connected (DEF-E3-241). Open: DEF-E3-241..247, DEF-E3-84 retest; email copy of the stage warning and the licence-issued notice fix not re-run.
- [ ] Module 17 — 13 cases
- [ ] Module 01 — T01-04-A/B/C, T01-05-A
- [x] T15-03-B — PASS 2026-12-23 (isolated draft, full redress journey on screen; change 0288). Modules 14-15: 42 of 42. Workbook v19: 334 of 369 (226 main, 108 isolated draft).
- [x] T02-06-B (PASS 23 Dec)
- [x] Modules 14-15 merge preparation (23 Dec): the app's 7 newer database changes (0288-0294) copied in unchanged; this draft's changes renumbered 0295-0297 after them; migration check clean. Refresh reconciliation restored the three changes after the app's newest; affected regression checks are recorded below.
- [x] DEF-E3-256 (High) closed 23 Dec: all complaint child records, the complaint list and complaint actions follow the complaint's own access (changes 0296, 0297); DEF-E3-260 (High, found in the same run: complaint list and about 20 actions had no regulator limit) closed.
- [x] DEF-E3-257 complaints part closed 23 Dec (staff without a portfolio limited to their own regulators).
- [ ] Owner decision DEF-E3-262: the enforcement "view all entities" permission still reads every regulator's enforcement cases (kept as an explicitly granted permission).
- [ ] Dependency DEF-E3-258: no QA-B1 jurisdiction rules in the app and no screen to publish them; the rules stay as example data in the draft only.
- [ ] Acceptance note: the migration check flags the app's own 0290 (My Work assignment rules, another developer, already applied in the app) for dynamic SQL; not changed here.
- [x] Module 19 - 16 of 24 PASS (23 Dec; was 7). Workbook v19: 342 PASS of 369 (235 main, 107 isolated draft), 27 remaining. Changes 0288-0294; report OLRAS_Module_19_Test_Report_2026-12-23.pdf.
  - [x] T19-01 My Work (take / pass on / reassign), T19-05 failed-job recovery, T19-07-B/C, T19-08-B
  - [ ] T19-03-A/C not run: owner declined the live Fit & Proper switch-off; server-side package rule not built untested (DEF-E3-267, G04)
  - [ ] T19-06 blocked: backup restore is an owner action in the same live project; no approved recovery targets
  - [ ] T19-07-A partial: 18 of 20 screen openings within 3 s at 20 sessions; Dashboard and Conduct about 4 s once each (DEF-E3-264)
  - [ ] T19-08-A partial / -C not run: release publish is the owner's action
  - [ ] Observe the first scheduled Fit & Proper runs (monitoring 12:00 UTC, cycles 03:00 UTC) - DEF-E3-259
  - [ ] Owner: 33 stopped licence set-up jobs remain; run again from Integration Manager if wanted
  - [x] 23 Dec open-items run (second run, evidence EV-E3-M19-R2): Module 19 now 19 of 24 PASS, 2 Partial, 3 Blocked. Workbook v21: 346 PASS of 369 (238 main, 108 isolated draft), 23 remaining; v21 restores the Module 19 results lost from v19/v20. Report OLRAS_Module_19_Open_Items_Report_2026-12-23.pdf. Changes 0298-0302.
    - [x] Switched-off modules refused by the server and their jobs stopped; live Fit & Proper test 08:06-08:07 UTC (T19-03-A/C PASS)
    - [x] Expiry rules hidden from signed-out visitors; not-found answers; focus; contrast; DEF-E3-68 closed by owner decision
    - [x] Published 08:23 UTC and checked live (T19-08-C PASS; T19-08-A Partial - rollback not rehearsed)
    - [x] Super Administrator level removed from licensing_supervisor, licensing_officer, qa-e4-officer (it had let a refusal check switch the package to A for 12 s; restored)
    - [ ] T19-07-A Partial: 17 of 20 openings within 3 s; Dashboard 4.6-8.7 s - operational summary needs restructuring or more capacity (workbook DEF-E3-279)
    - [ ] T19-06 Blocked: targets approved (24 h / 4 h); owner to give newest backup time and time a restore of an export into a separate project
    - [ ] Fit & Proper re-screening fix deployed (workbook DEF-E3-285): observe the 12:00 UTC scheduled run
    - [ ] Closed-while-off record rule exists for Fit & Proper tables only; other modules rely on permission checks and job stops
    - [ ] Not yet published: change 0302 is live (database), fp-screening-run is live; no screen change is waiting
  - [x] 23 Dec remaining-cases run (third run, evidence EV-E3-M19-R3): all five open cases reviewed; Module 19 remains 19 PASS / 2 Partial / 3 Blocked. Workbook v23: 359 PASS of 369 (251 main, 108 isolated draft).
    - [x] T19-07-A / DEF-E3-279 improved by 0314: the ten application totals and five oldest pending rows now use one caller-scoped pass. Results identical for seven staff roles and four sector choices plus one available external account; 18 focused tests pass. Mixed 20-session run still 17 of 20 within 3 s (Dashboard 3.35 / 3.28 s, Integrations 4.07 s once), so Partial remains.
    - [ ] T19-06-A/B/C remain Blocked: owner must record the newest backup time and time a restore of an exported copy into a separate Postgres project; built-in restore replaces this live database and excludes files.
    - [ ] T19-08-A remains Partial: owner-controlled History rollback and re-publish were not rehearsed; current release unchanged.
    - [ ] No publish, merge, package switch or business-record change in this run.
- [ ] Four partial cases run (23 Dec, owner request; evidence EV-E3-4P-R1, .lovable/reviews/platform-ops/four-partials/)
  - [x] T01-05-A PASS: step escalation settings were never acted on (DEF-E3-305, fixed by 0316 + overdue job); proven by the 11:00 UTC scheduled run on APP-2026-002072 and on screen.
  - [x] T19-08-A PASS: live rollback rehearsal 11:09-11:15 UTC (previous screens live 11:12:43, current back 11:15:32); counts unchanged.
  - [ ] T19-07-A still Partial: live runs 18, 19, 15, 17 of 20 within 3 s after 0315; needs more server capacity or deeper restructuring.
  - [x] T02-06-B PASS: older link, single use, refusals, no portal entry and expiry (refused at 62 minutes, 12:03 UTC) proven with genuine links (5 owner-approved emails; original password restored). Workbook v24 and report issued.
  - [x] Independent code review: 2 High findings fixed and retested (0317; step escalation notice is server-only).
  - [ ] Open: DEF-E3-306 (tier escalation notice goes to all supervisors, shows internal id), DEF-E3-307, DEF-E3-308.
- [ ] Consolidated report, defect register, build/test results.

## Latest draft refresh (2026-12-22)
- [x] Updated to app revision 2927e071ca55; preserved Module 08/09 work and all draft changes.
- [x] App migrations 0000–0229 preserved; draft migrations relocated to 0230–0250; compatibility check and 14 focused tests passed.
- [ ] Main-environment verification and independent review remain unperformed; no acceptance or publication.

## M12-M13 final acceptance checks (2026-12-22, 10:58-11:20 UTC) - 33/33 in the isolated draft
- [x] Reports issued for management response visible to the institution (0245); working drafts and other institutions hidden
- [x] Read-only officer checked against existing role and scope; no permission added
- [x] Institution overview findings (DEF-E3-188 fixed, 0246) and findings report regression
- [x] Compatibility with the saved copy of the app (0000-0225 unchanged, draft 0226-0246), build OK, 35/35 server checks, 18/18 focused tests
- [x] Functional tracker, workbook v14, consolidated report, architecture notes
- [ ] Independent review and main-environment verification (after the owner accepts; not done here)

## M10-M11 final closure (2026-12-22, 06:50 UTC) - 45/45
- [x] T11-02-A (0201), T11-03-A (0202), DEF-M11-10 (0203), regulator review of SA-M1011-001, tests, tracker, workbook v10, report
- [x] Updated from main 604f85ed5671; draft changes renumbered 0193–0203; legacy correction protection 0204 and skipped-main restoration 0205 verified.
- [ ] DEF-M11-09 larger methodology content (not in scope by instruction)

## M10-M11 closure - certification-methodology run (2026-12-22, parked at credit check-in)
- [x] Cause of the four validation failures; copy defects fixed (0199, 0200)
- [x] Supervisory-action access (0197, 0198) verified with an institution account
- [x] Methodology versioning, independent approval, activation, mismatch refusal, history unchanged (on screen)
- [x] T11-03-A: finish source-reference tests on SUP-AML_CFT-2026-00005 (entry form now a source list)
- [x] T11-02-A: owner decision on the question list for an excluded factor
- [x] DEF-M11-10 header submit button opens no review round
- [x] Rule tests for 0197-0200, workbook, 45-case report, tracker rows

## AML/CFT final closure (five cases) — 2026-12-22, started 05:58 UTC, max 90 min
- [x] Scoring "Copy from previous version" checked on screen; policy-basis consistent case seen; refusal case NOT reached (blocked by DEF-M11-09)
- [x] Methodology New version / Activate added; server rule 0196 in place (rule test only; browser activation blocked by DEF-M11-09)
- [ ] DEF-M11-09: AML-CFT-RBA 2.0 fails four inherited structural checks, cannot be submitted - needs owner direction (fix content in studio or use another methodology)
- [ ] One shared version (facts, materiality rule and published scoring done; approval, activation, package 1.2 open): materiality rule, structured facts, source mappings; approve, activate, scoring copy, package
- [ ] History untouched by activation (pinned versions, fingerprints, runs, approved ratings, risk of record compared before/after)
- [ ] T11-01-A/C, T11-02-A, T11-03-A/C on one connected assessment
- [ ] Supervisory actions (not changed; response/event read rules must move to the scoped check first, then retest with a new action): unissued actions and internal notes not exposed to institution users
- [x] Tests, checkpoint, tracker, save (workbook unchanged: no case status changed)

# Modules 10-11 final closure — 2026-12-22 (start 05:25 UTC, limit 120 min, this draft only)
- [ ] 1 Readiness: apply saved fixtures (outside db/seed.sql), sign-ins, numbering check against the app.
- [ ] 2 T10-01-A: ratio on submitted and corrected return through the existing pipeline (expected 12.00).
- [ ] 3 DEF-M11-08: one server rule for methodology, policy package, calculation configuration and pinned basis.
- [ ] 4 One AML/CFT configuration cycle and connected journey: T11-01-A/C, T11-02-A, T11-03-A/C.
- [ ] 5 0165/0175 overlap: one mechanism for institutions' supervisory actions; response, history, evidence keep working.
- [ ] 6 Closure: tests, rule verification, build, checkpoint, tracker, workbook, 45-case report, commit. No accept/publish.

# Modules 06–07 — close five Partial cases, 2026-12-22
- [x] Address and key-person change services and the Fit & Proper request gap reproduced in QA-B1, fixed (changes 0180–0192) and retested in the browser.
- [x] T06-03-A/C, T06-04-A/C, T07-05-C now PASS; Module 06 24/24, Module 07 21/21; workbook v9 and tracker updated. DEF-E3-131 closed.
- [x] Owner decision: institutions answer institutional Fit & Proper requests only; personal declarations stay private.
- [ ] Limits not yet exercised: branch/establishment change, obligation effects, real screening and committee decision, a separate supervisor as final approver, connected reports.
- [ ] Still open: DEF-E3-124, -132, -133; DEF-E3-126 remainder (owner). qa-e3-applicant account is inactive.

# Modules 10-11 isolated draft run — status after update from the app, 2026-12-21
- [x] 39 of 45 PASS; workbook v8, tracker v7, 45-case report and checkpoint `.lovable/reviews/m10-m11-checkpoint.md` saved. Draft structure changes renumbered 0167-0179 after the app's 0166.
- [ ] T10-01-A: no Equity to Assets value on resubmitted CV2-E03-2025-Q4 (expected 12.00); cause not confirmed.
- [ ] DEF-M11-08 (owner decision): package methodology versus applied methodology. Keeps T11-01-A and T11-01-C Partial.
- [ ] T11-02-A, T11-03-A, T11-03-C: need a published methodology with a materiality rule and structured facts, and its scoring policy.
- [ ] Owner decision: institutions seeing their own actions is fixed twice (app 0165 and draft 0175 with a hook change); choose one.
- [ ] This draft's data has not received the app's changes 0157-0166; run the migration-history check before the next structure change.

# Modules 10-11 isolated draft run — 2026-12-21 (start 11:12 UTC, limit 4 h)
- [x] Safety: no scheduled jobs registered; QA addresses and unknown-origin emails are held; set-up packs 04 and prudential part of 05 applied.
- [x] Shared fixtures loaded (20 institutions, 91 filings, group, payment operator, 16 QA staff); files kept outside the repo.
- [x] T10-01-A/B/C pass (0157-0159, threshold form, formula field).
- [x] T10-02, T10-03, T10-04 pass (0160-0164, accepted-return picker, escalation link, group scope, exposure currency). T10-01-A set back to Partial.
- [ ] T10-05 parked mid-way: stress-scenario screen written, not yet opened in the browser. T10-06, T10-07 not started. Checkpoint: `.lovable/reviews/m10-m11-checkpoint.md`. Stopped at the user's request, 2 h 53 min of the window unused.
- [ ] AML/CFT T11-01..08 (24 cases) not started.
- [ ] Closure: retests, build, tests, tracker, workbook, 45-case report. No accept/publish.

# Modules 06–07 — 2026-12-21 (run 6)
- [x] Module 06: 20 PASS / 4 Partial; Module 07: 20 PASS / 1 Partial; nothing Not tested. Workbook `OLRAS_Master_Certification-E3_v7.xlsx` (149 PASS of 369).
- [x] Fixed and retested: DEF-E3-125 to DEF-E3-130 (0163-0166). Owner approved: institution users see and answer supervisory actions of their own institution only.
- [ ] DEF-E3-131 (owner decision): address-change and key-person-change post-licence services cannot be approved - no form can record the change for approval; allowing the QA-B1 test services was not enough. Keeps T06-03-A/C and T06-04-A/C Partial.
- [ ] DEF-E3-126 remainder (owner decision): four access routines still find an institution through its first licence only; changing them lets institution users reach their later licences everywhere.
- [ ] T07-05-C: no Fit & Proper assessment request exists for institution users to answer.
- [ ] Open defects: DEF-E3-124 (false "failed to publish" message), DEF-E3-132 (in-app notices for licence/institution created fail), DEF-E3-133 (minor screen points).

# Modules 01–03 Partial cases — 2026-12-21 (run 3)
- [x] Propose a change form (address / ownership, with supporting document) on My Institution → Changes and the staff structure page (0160, 0161); staff review unchanged.
- [x] Module 01: 14 PASS / 1 Partial / 3 Not tested; Module 02: 17 PASS / 1 Partial; Module 03: 18 PASS. Workbook `OLRAS_Master_Certification-E3_v6.xlsx`.
- [x] Fixed and retested: DEF-E3-112 to DEF-E3-119 (0162: registration records readable only with the registration permission - owner approved).
- [ ] T01-05-A: automatic escalation needs 20 working hours to elapse; recheck APP-2026-002056 path after that time, or owner approves a shorter QA-B1 time limit.
- [x] T02-06-B: second use and expiry proven 23 Dec with owner-approved mailboxes (PASS); lockout after wrong passwords (DEF-E3-122) remains an owner decision.
- [ ] T01-04-A/B/C: policy governance not tested - AML/CFT frozen by owner.
- [ ] Owner decision DEF-E3-121: which staff roles may review institution changes (today Super Admin only); whether a change linked to a regulatory request may be approved by its proposer.
- [ ] Low, open: DEF-E3-120 (no candidate offered in Identity Resolution Queue), DEF-E3-123 (labels, City/Town check, Read Only person page stays loading).

# Modules 02–03 run — 2026-12-21
- [x] Module 02: 14 PASS / 4 Partial; Module 03: 7 PASS / 5 Partial / 1 Blocked / 5 Not tested. Workbook saved as `OLRAS_Master_Certification-E3_v4.xlsx`.
- [x] Fixed and retested: removed user kept institution access (0153); Primary User change switched on by owner and approval fixed (0154, 0155); Ltd/Limited name matching (0156); supervisor approve button on matching cases; colleague's open request dead end; deactivated sign-in wording (unit test only).
- [x] Owner decision: institution roles limit returns only; any approved user may start licence requests.
- [x] DEF-E3-105/106 fixed after owner decision (0157: own institution only; request start works); DEF-E3-110 (0158 request state order) and DEF-E3-111 (0159 display name) fixed. Module 03 now 11 PASS / 5 Partial / 2 Not tested; workbook v5 saved.
- [ ] Still open: T02-01-C fresh registration with code; T02-04-A return submission refused by role; T02-05-C needs sign-in for a holder of the QA-E4 role; T02-06-B lockout and expired link; T03-02-A identifier match; T03-03-A address change with evidence; T03-04 persons (no create screen found); T03-05-A/C indirect ownership and conflicts (no screen to compose a change set).
- [ ] Low, open: DEF-E3-107 (former users still see applications they filed - owner decision), DEF-E3-108, DEF-E3-109; matching case ERC-20261221-48052 left open.

# Modules 01–03 report follow-up — 2026-12-21

- [x] Tested services, form validation, workflow versioning/refusals, fee/calendar calculations; fixed proven defects (0140–0142, registration malformed body); updated report with 9 new PASS.
- [ ] Modules01–03 not fully certified:22 PASS /4 Partial /28 Not tested. Policy governance classification (AML frozen);32 cases still outstanding, including identity/registration positive journeys, session boundaries, ownership/party changes and automatic escalation.

# Roadmap

- [ ] DEF-E3-119: limit registration reading to staff holding the registration permission (owner approved 2026-12-21), retest T02-05-C

## Fit & Proper (Module 05) isolated run — 2026-12-21
- [x] Email/outside-service safety proven in this draft (declaration notices suppressed as QA addresses).
- [x] Minimum temporary QA setup in the draft's data only (no seed/snapshot file changes).
- [x] DEF-E3-56 fixed and retested; application-link routine, card, register, birth date, conditions tab, institution page and conditional vote fixed and browser-verified.
- [x] All 18 T05 cases pass in this draft. Main-environment certification results are unchanged; evidence is in `.lovable/reviews/functional-tracker.md`.
- [x] Six owner decisions built and browser-retested: regulator scope, Conditionally Fit licensing gates, recusal, conditional voting, officer application access and committee creation.
- [x] Closure checks completed: invitation access, eligible Add Member list, 41 focused tests and build. Actual final licence approval deferred to the main environment by owner decision; use an existing complete application.
- [ ] Main-environment verification and final licence approval remain outstanding; draft not accepted or published.



## Modules 06–07 Partial cases — 2026-12-21
- [x] Nine Partial cases reviewed; DEF-E3-74 fixed (change 0132) and retested with real officer accounts.
- [x] Run 2 with the supplied certification accounts (shared certification password secret; all QA-registered, 0 notifications): T06-06-B and T07-03-C now PASS; T06-08-C, T07-03-A, T07-05-A narrowed to one gap each. DEF-E3-87 (institution name shown as "Entity") fixed and retested. Evidence in the functional tracker.
- [x] Run 3: T07-05-A now PASS; T06-06-A re-run with officer and supervisor as separate people (licence Active again); DEF-E3-88 (raw error on licence action form) fixed.
- [x] Owner decision 2026-12-21: one officer may do every suspension/reinstatement step; DEF-E3-70 closed as accepted, no change built.
- [x] DEF-E3-71 built (change 0135): future-dated suspension keeps the licence Active with the plan shown; takes effect on its date via the daily check. Retested on LIC-2026-000168; T06-06-A PASS.
- [x] Institution notices built (change 0134): suspension scheduled / in effect, reinstatement, appeal determination, portal-user request decision; in-app verified, email held for test origin.
- [x] DEF-E3-86 built (change 0133, create-web-user): account creation completes the approved add-user request with the requested role. Retested with UAR-2026-5F235663; T07-03-A PASS. T06-08-C PASS with LAP-2026-00002.
- [x] S16 access tests run on Coral Harbour; access restored. Selector fault fixed.
- [x] Finding S17 item 1 approved and applied (0136): internal standing required for returns staff fallback and membership read/manage policies. Primary/Secondary own summary succeeds, never-member summary refused and other-member rows hidden; revoked Secondary summary refused; Returns Officer summary succeeds. No records or role grants changed. Wider item 2 unchanged; full fresh S16 date-boundary rerun still outstanding, so T07-03-B and T07-07-B remain Partial.
- [x] Run 5: T06-01-A, T07-03-B and T07-07-B now PASS (97 of 369). Renewal run twice on LIC-2026-000168 under QA-B1 (APP-2026-002053, APP-2026-002054); fixes DEF-E3-90 (0137), DEF-E3-91 (0138, perform-workflow-action, approver message), DEF-E3-93, DEF-E3-94, DEF-E3-95.
- [x] DEF-E3-89: owner decision 2026-12-21 - keep QA test service only. Post-licence final approval stays refused for every service except the QA-B1 renewal test service; no further change.
- [x] DEF-E3-92: owner approved fixing all licences. 0139 records the institution as holder at issuance; 12 licences corrected (LIC-2026-000168 earlier, plus 033, 034, 149, 163, 164, 165, 167, 169, 170, 171, 172). Undo: `.lovable/reviews/licensing/rollback-0139_licence_holder_is_the_institution.sql`.
- [ ] 52 certification fixture licences of "Certification - Pre-Licensee" still name the applying account as holder - left unchanged (fixture data, no institution users; one would lose its only reader). Needs an owner decision only if those fixtures must renew.
- [ ] DEF-E3-98: post-licence requests that change institution details cannot complete final approval - waits on an owner decision about the approver's permissions. DEF-E3-96 and DEF-E3-97 (template actions, wording) open, low.
- [ ] DEF-E3-95 form delete change not yet exercised in the browser.
- [ ] Known limit: a due planned suspension is applied by the daily check; the on-action application is undone if the officer's action is refused in the same step.

## Modules 01–03 certification — 2026-12-21
- [x] Review all 54 original cases; retain 13 historical PASS, 6 Partial and 35 Not tested without upgrades.
- [x] Execute 13 safe supporting browser checks and 116 focused automated regressions; all passed. Lint baseline failed (76 file/rule entries); no app changes.
- [x] Deliver row-by-row status workbook with preserved acceptance criteria, supporting checks and outstanding work. Not final certification.
- [x] Owner authorized testing here on the shared live service at 06:08 UTC, synthetic QA-B1 accounts/records only, no real emails or charges; supersedes the isolated-project choice.
- [x] Fresh safe run: 13 browser supporting checks and 132 automated tests in 18 files passed. No certification upgrades or record changes; current preview user is not QA-suppressed.
- [ ] Full 41 outstanding cases and fresh end-to-end retest of 13 historical PASS wait on separate authorized QA-B1 sessions. Sign-in as the active, suppressed QA administrator was refused: only workspace owners/admins can select another auth user. Do not retry until the prerequisite changes; current non-QA session is read-only for this run.

## Emerald Isle AML/CFT records — 2026-12-18
- [x] Read company data and check the published-site assessment form; existing perimeter applies, no assessments or official risk state.
- [x] STOPPED by owner: Leave AML/CFT unchanged. Governed creation refused programme_not_in_effective_policy; no records created and no correction authorized.
- [x] Assessment calculation/review/publication and follow-up not performed; task closed unchanged by owner instruction. General Risk rating stays separate; no invented official score entered.
- [x] Published-site Entity 360 AML panel, general Risk rating and All AML/CFT work search verified empty. Read-back confirms zero assessments/risk states and unchanged perimeter; private inventory 10-aml-record-preparation.md saved.

## Aisha presentation email replacement — 2026-12-18
- [x] Verify existing profile/sign-in agreement, durable QA registration and destination availability.
- [x] Prepare an exact-account managed email-change exception; 14 email-decision/suppression regression tests pass and build checks pass.
- [x] Owner approved the limited service update; existing account email changed through the authorised command. Published-site user-list reload, new-address fresh sign-in, My Institution and existing licence verified. Registry recipient hold and unchanged membership/roles confirmed; no notification/dispatch rows for this change.

## Configurable Return Workflow — 2026-12-17
- [x] Owner chose configurable Return Workflow levels for return filings; original-role/Specific-User approver restrictions remain unchanged.
- [x] Applied migration 0122: published-version pinning, level authority, final-only acceptance, correction restart and legacy in-flight preservation; no existing filing rows changed.
- [x] Updated the staff filing screen with pinned levels and current-level actions; 39 focused tests passed and Preview build is OK.
- [x] Exercised synthetic annual and quarterly filings through Level 1/final approval plus correction, resubmission and send-back; legacy in-flight controls verified unchanged. Evidence: `.lovable/reviews/returns/return-filing-configurable-workflow-verified-2026-12-17.md`. No temporary QA access was added.
- [x] Apex Return Workflow created through the normal admin screen and published as corrected v2: Level 1 and Level 2 both use Super Admin and allow Approve, Reject and Send Back. Final read-back and temporary-QA-access cleanup verified; no further filing or notification test. Evidence: `.lovable/reviews/workflows/apex-return-workflow-2026-12-17.md`.
- [x] Real Estate end-to-end run: owner opened 2027-Q1 early and marked the two test accounts as test identities; FIL-2026-000002-f001 submitted, approved at Level 1 then Level 2 on Apex Return Workflow v2 in the browser; 0 emails sent; temporary filing access removed. Evidence: `.lovable/reviews/returns/real-estate-two-level-verified-2026-12-17.md`.
- [ ] Owner review required: normal notifications sent 40 emails to 8 configured recipients because these certification identities were not QA-suppressed; delivery logs preserved and no further workflow test actions taken.

## Employee account email — 2026-12-17
- [x] Found missing send_email on Employee Management; request setup email for employee creation, return honest acceptance/failure outcome, preserve QA suppression and never email passwords. Five mocked tests passed (62 combined); build OK; function deployed.
- [ ] Real inbox delivery and signed-in Employee Management journey remain unverified; require approved safe sessions/mailbox. Existing employee untouched; no historical resend or scheduler activation.

## Application payment buttons — 2026-12-17
- [x] Separate owner payment access from read-only answers; 57 tests and simulated real-panel browser check passed, including opening offline payment. No payments or records changed; live account remains unverified.

## Developer Form fee — 2026-12-17
- [x] Add owner-confirmed fixed XCD 100 Application Fee scoped to DEVELOPER FORM; read-back confirmed hierarchy, amount and active status. Existing submitted APP-2026-002050 unchanged; 37 existing payment tests passed. Exact addition/retirement rollback preserved.
- [ ] Applicant payment → Finance verification browser journey waits on an eligible unsubmitted application and approved synthetic applicant/officer sessions; no payment, notification or provider activation performed. Evidence: `.lovable/reviews/payments/developer-form-fee-2026-12-17.md`.

## Applicant application view — 2026-12-16
- [x] Follow-up: reproduced Current Step with authenticated external application-view permission; use resolved staff audience rather than module access. 22 focused tests and real-page simulated Chromium checks passed for pre/post applicants and staff. Live account unverified; no records, permissions or settings changed. Evidence: `.lovable/reviews/applications/applicant-current-step-recheck-2026-12-16.md`.
- [x] Hide Current Step from external pre/post users, including direct workflow links; preserve staff review.
- [x] Add bottom-right Details Preview for saved, pinned form answers without declaration or submission.
- [x] 48 focused regressions passed; Chromium checked both pre-licensee and Primary User on the real detail page with simulated responses: direct workflow link falls back to Details, Current Step absent, saved-answer Preview opens/closes without declaration or submission. Live signed-in records not exercised; no records or emails changed.

## Other-device sign-out — 2026-12-15
- [x] Add server session validation on visible polling/focus; preserve initiating device and reject misleading success on failures.
- [x] Six regressions passed; two isolated browser contexts verify failure/retry, current-device preservation and remote-device return to Sign In. Preview build OK. Evidence: `.lovable/reviews/auth/remote-signout-2026-12-15.md`.
- [ ] Live two-device verification requires approved existing synthetic sessions and authorized publication; no genuine accounts used, no records or Auth configuration changed.

## Registration submission direct download — 2026-12-15
- [x] Replace the shared submission receipt Print fallback with a direct PDF copy; preserve submission records.
- [x] Audit acknowledgement download paths and make existing authorized PDF Download save directly; deliberate Print actions stay unchanged.
- [x] Actual success-page Download passed on desktop/mobile with synthetic display state, no print/new tab/navigation. Downloaded PDF rendered and inspected; 11 tests passed; build OK. Evidence: `.lovable/reviews/files/registration-submission-download-2026-12-15.md`. Full registration submission and signed-in stored-PDF journey not exercised; no real records changed.

## Form creation required selections — 2026-12-15
- [x] Follow-up: show taxonomy errors alongside empty-field errors; normalize the legacy internal creation/edit link and enforce its taxonomy in the shared save guard. 38 regressions passed; browser checked six form types with mocked responses, empty/name-only/partially selected forms all blocked without writes, each corrected selection cleared its own error. No genuine account or records used. Evidence: `.lovable/reviews/forms/form-selection-recheck-2026-12-15.md`.
- [x] Require Sector, Sub-sector and Category on all form editors that offer them, with inline errors; share the check with browser saves and multi-sheet import.
- [x] 45 regression tests passed; preview build OK; actual creation URL redirects signed-out visitors to Sign In. Evidence: `.lovable/reviews/forms/form-creation-taxonomy-2026-12-15.md`. No records changed.
- [ ] Signed-in live creation verification requires an approved existing synthetic staff session.
- [x] Owner chose screen checks only; server rules and existing records remain unchanged.

## Content Management (Privacy Policy, Terms & Conditions) — 2026-12-14
- [x] Content Management moved alongside Branding in the existing Administration → System & Integrations → Settings screen. 15 tests passed; isolated desktop/mobile browser checks cover card navigation, both rich-text editors, preview, draft save, publish cancellation/confirmation, update, history and public display. Real staff sign-in and server writes remain unverified; no real legal content changed.
- [x] Versioned storage, permission area, Settings screens, public pages, link redirection
- [ ] Signed-in administrator journey (save draft, preview, publish, edit published, history) not clicked through — needs a staff sign-in
- [ ] Owner to grant Content Management permissions to non-Super-Admin roles in Roles, and to write and publish the real legal text

## Registration PPOC tab (2026-12-14)
- [x] Removed delegated PPOC mapping summaries from Web Users without changing account management.
- [x] Added read-only registration PPOC tabs and direct links to Entity 360 and institution detail, guarded by registration view access.
- [x] 38 focused tests passed; full type check clean; preview build OK. Browser verified the actual Vieux Fort registration values, both direct links, mapping-column removal, missing-registration and failed-read states, with no page errors or record changes. Evidence: `.lovable/reviews/entities/registration-ppoc-tab-2026-12-14.md`.

## Entity360 selected institution snapshot (2026-12-14)
- [x] Copied the approved institution identity, party and organisation into this draft only. No authentication, AML/FSRA/STR, notification or other business-history import. Licence excluded because insertion creates new supervisory/reporting records. Real snapshot stays out of committed example data.
- [x] Real institution browser check passed at 1138x626 and 1280x1800 without mocked responses: navigation and date control reachable; actual Web Users service returned HTTP 200 with no profiles, matching source inventory (no memberships/access/PPOC links either); reload passed and no browser errors. Primary/Secondary real-user coverage unavailable for this institution. Scope and exclusions: `.lovable/reviews/entities/entity360-institution-snapshot-2026-12-14.md`.

## Entity 360 left list and Web Users (2026-12-14)
- [x] Left section list gets its own scroll area capped to the screen, with "View as at a date" fixed beneath it; selected entry scrolls into view. Same cap applied to the AI report section list; User Manual, Role Management and Form Builder side panels read and already capped.
- [x] Web Users added under Identity & authorisation (existing panel reused; entry follows user-management view permission; server rules unchanged; link `?section=web_users`). 6 tests passed; browser check in this draft at 1138x626 and 1280x1800 as its Super Admin with a stand-in institution and stand-in web-user list (the draft holds no institutions) — last entry, historic-date control and Web Users panel reachable. Not checked against real institutions or as a non-admin officer.

## Whitespace-only new passwords (2026-12-14)
- [x] Reject whitespace-only passwords before reset/change/profile saves and manually entered account-creation/temporary-reset commands; preserve meaningful password spaces and existing credentials.
- [x] 47 focused tests passed; running Reset Password checks reject 8/16 matching spaces with inline messages and no save request. Build OK. Inventory: `.lovable/reviews/auth/password-whitespace-2026-12-14.md`.
- [ ] Real recovery and signed-in staff/creation journeys require approved existing synthetic sessions. Server-level whitespace enforcement remains unverified and backend changes are outside standing approval.

## Password-update field validation (2026-12-14)
- [x] Replace generic blank-password feedback with individual inline errors, red highlights and first-invalid focus on Reset Password, Change Password and Profile; preserve security and password-save paths.
- [x] 28 focused tests passed; running Reset Password browser check with mocked recovery verification passed. Code-read cross-screen inventory: `.lovable/reviews/auth/password-field-validation-2026-12-14.md`.
- [ ] Real emailed recovery link and signed-in password-change journeys require approved existing synthetic sessions; no real password was changed.

## Form row and field-width consistency (2026-12-14)
- [x] Make Field Properties Width follow the selected field's row Columns; one column is Full, and preserve existing saved schemas and answers.
- [x] Keep configured rows separate in repeatable registration entries; audit application builders, previews, applicant/review screens and persistence.
- [x] 19 focused tests passed; isolated real-module browser check and screenshot passed with no page errors; build OK. Evidence: `.lovable/reviews/forms/row-width-consistency-2026-12-14.md`.
- [ ] Exact signed-in administrator save/reopen and public repeatable-registration journeys need approved existing synthetic sessions; no genuine records used.

## Table validation timing (2026-12-14)
- [x] Keep typing from expanding earlier table errors into new red cell messages; corrections clear existing highlights independently. Preserve Next/Submit checks and saved answers.
- [x] 37 focused tests and browser shared-form timing checks passed; build OK. Cross-screen audit: `.lovable/reviews/forms/table-validation-timing-2026-12-14.md`.
- [ ] Exact signed-in applicant verification requires an approved existing synthetic session; no genuine account or records used.

## Required table-cell messages (2026-12-14)
- [x] Identify each missing projection cell by its configured column and period; show individual messages beside cells and count them separately on Next/Submit. Preserve structural table checks and saved answers.
- [x] 25 targeted tests passed; build OK. Browser shared-renderer check verifies both missing cells, first-cell focus, Next/Submit blocking, skipped-section checks, independent correction and zero values. No records written. Evidence: `.lovable/reviews/forms/table-cell-validation-2026-12-14.md`.
- [ ] Signed-in applicant verification needs an approved existing synthetic session; do not modify genuine records.

## Number-input plus-sign safeguard (2026-12-14)
- [x] Add plus refusal to the shared number control for keyboard, mobile insertion, paste and drag, preserving existing renderer negative rules and telephone/text inputs.
- [x] 20 regressions passed; browser shared-control checks refuse repeated plus, paste/drop and native insertion while preserving digits, deletion, stepping, negatives where allowed and telephone plus. Build OK. Code-read cross-screen inventory: `.lovable/reviews/forms/number-plus-safeguard-2026-12-14.md`. Signed-in applicant verification remains unexercised; no backend or saved-record changes.

## Approval email security-link report (2026-12-14)
- [x] Rechecked both supplied screenshots: the email dated 2026-12-09 links to the retired boj.skntreasury.com/login address. Read-only live checks confirm the portal setting and approval trigger already use https://olras.mishainfotech.com/login following the approved 2026-12-10 correction. Browser click opened that current address in a new tab over verified HTTPS and showed Sign In; no email, approval, account or configuration was changed. Existing delivered emails cannot be rewritten. Evidence: `.lovable/reviews/notifications/approval-email-link-recheck-2026-12-14.md`.

## Uploaded-file size labels (2026-12-11)
- [x] Share one byte-based formatter across upload queues, form files and attachment lists: sizes at or above 1 MB display in MB with two decimals; smaller sizes retain KB/B. Both supplied examples and the 1 MB boundary verified; 121 targeted tests passed, preview build OK. Browser checks of real complaint upload rows and submitted attachment rows show 5.25 MB / 4.67 MB / 1.00 MB / 500.0 KB on desktop/mobile without runtime errors. Stored metadata and upload limits unchanged; signed-in application journey not exercised. Code-read audit: `.lovable/reviews/files/file-size-labels-2026-12-11.md`.

## Same-name supporting-document replacement (2026-12-11)
- [x] Wire the warning's Choose a different file button directly to an enabled picker across shared replacement, registration and Document Store. 54 replacement/upload/removal tests passed; browser shared-control check confirms warning → native picker → different file → confirmation, Cancel retains the original and confirmed replacement runs once, with no runtime errors. Signed-in application navigation still redirects to Sign In; genuine records unchanged.
- [x] Refuse a replacement matching the original filename, case-insensitively, with a warning; leave different-name replacement and permissions unchanged.
- [x] 61 replacement/upload/registration regressions passed; browser checked same-name and uppercase rejection, original retained, Cancel and different-name replacement; preview build OK. Code-read audit covers shared application lists, Registration and Document Store (`.lovable/reviews/files/same-name-replacement-2026-12-11.md`).
- [ ] Signed-in live replacement remains blocked pending an approved existing synthetic applicant session; do not modify genuine records.

## Duplicate supporting-document uploads (2026-12-11)
- [x] Add one filename-based duplicate check to both supporting-document queues, checking caller-readable legacy, secure, form-field and current-version attachments on selection and immediately before upload; keep Replace separate and retain failed uploads for retry.
- [x] 67 tests passed; browser checked existing PDF/DOCX rejection, unique staging, uppercase queue repeats and a mocked unique batch upload, with accessible desktop/mobile warnings and no runtime errors; preview build OK. Cross-app source audit: `.lovable/reviews/files/duplicate-supporting-documents-2026-12-11.md`.
- [ ] Signed-in live application verification needs an approved existing synthetic applicant session; do not modify genuine records.

## Supporting-document replacement (2026-12-11)
- [x] Add visible, confirmation-backed Replace to editable own supporting-document rows using the existing upload validation, scan queue and row permissions; preserve stored original bytes and read-only lists.
- [x] 45 replacement/removal/file-action tests passed; browser control check confirms chooser, Cancel retains, confirmation updates once and no runtime errors; preview build OK. Shared list covers New Application Documents and review, Application Forms and Post-Licence Forms wherever existing workflow editability permits.
- [ ] Signed-in replace → reload → review check blocked pending an approved existing synthetic applicant session; do not modify genuine application records.

## Confirmed document removal (2026-12-11)
- [x] Add a shared confirmation-backed Remove action to editable supporting-document lists, form uploads, registration documents, payment proof and batch queues; preserve read-only/submitted screens and stored version history. Document Store deletion also asks first.
- [x] 60 focused tests passed; browser checks of real shared controls and staged uploads passed on desktop/mobile (Cancel retains, confirmation removes, Office download preserved, no runtime errors); preview build OK.
- [ ] Signed-in removal and reload verification blocked: requested application redirects to Sign In; no existing approved synthetic applicant session available. No existing application/file records changed. Evidence: `.lovable/reviews/files/document-removal-2026-12-11.md`.

## Independent file-action feedback (2026-12-11)
- [x] Isolate loading and repeat-click prevention to the clicked filename, Preview or Download control in the shared file actions; retain external access disabling.
- [x] 50 file-action/access regressions passed; preview build OK. Browser checks on the real shared control confirm only the clicked icon/filename fades, Download works while Preview is loading, and sample text previews/downloads correctly (no runtime errors or stored-record changes). Signed-in application screens were not exercised.

## Consistent application dates (2026-12-11)
- [x] Standardize date entry, table dates and application review/display to yyyy-mm-dd without changing saved values.
- [x] 35 date/form/review regressions passed; preview build OK. Browser component checks show matching entry/review dates in US/UK locales and Los Angeles/Kolkata timezones, with no runtime errors.
- [ ] Signed-in applicant journey blocked: browser redirects to sign-in; no existing authorised synthetic applicant session available. No saved records changed.

## Application View mode (2026-12-11)
- [x] Rename applicant action to Edit; keep submitted-edit approval unchanged.
- [x] Make applicant detail/View read-only, including withdrawal, uploads, payment, RFI responses, correspondence and submission.
- [x] Run regressions: 45 passed; preview build OK and no runtime errors on navigation.
- [ ] Signed-in View/Edit journey (blocked: browser redirects to sign-in; no existing authorised synthetic applicant session available). No application records changed.

## Applicant Edit and Cancel actions (2026-12-11)
- [x] Restore owner actions matching existing server status rules; submitted records use Request Edit, cancellation asks first and refreshes server results.
- [x] Run action regression tests: 27 passed; preview build OK, no runtime errors on navigation.
- [ ] Signed-in Edit/Request Edit/Cancel journey (blocked: browser redirects to sign-in; no existing authorised synthetic applicant session available). No real application cancelled.

## Working Regulator on other admin pages (2026-12-11)
- [x] Review of 13 pages: `.lovable/reviews/working-regulator-other-pages-2026-12-11.md`.
- [x] Owner decision: leave the 13 pages as they are; no removal.

## Approval Workflows regulator banner (2026-12-11)
- [x] Remove banner; require an explicit authorised regulator in New Workflow and preserve list scope and existing ownership.
- [x] Run regression tests: 39 passed, including blank/legacy/V2 creation; build OK. Cross-page audit saved in `.lovable/reviews/workflow-regulator-banner-2026-12-11.md`.
- [ ] Signed-in workflow page verification (blocked: browser reaches sign-in, no approved existing synthetic QA session available).

## Admin Control Panel navigation (2026-12-11)
- [x] Correct index selection and separate repeat-click suppression from highlighting.
- [x] Run sidebar regression tests: 27 tests passed; preview build OK.
- [ ] Verify signed-in desktop/mobile navigation and collapse/reopen in an authorised existing QA session (blocked: browser opens sign-in; no approved QA session supplied for this request).

Work for EV-E4-39 runs in the draft "QA Certification EV-E4-39 (resume)" (drft_01m9f90kv7fs1952dw4cfzwgar), not in the main project.

- [ ] P5 / P5b / P6 trial with rollbacks in the draft database; one approval request for the shared database (waits on owner approval to apply)
- [ ] Fresh-database migration failure from CI run 1820 fixed where it stops; frontend tests, lint, authorization checks (ripgrep) green; full Supabase CI run as proof
- [ ] Verification from T01-05-B through Batch G; tracker, workbook and inventory updated per batch

- [x] APP-2026-002027 stuck required form repaired (owner approved); requirement now follows the held form version (0097)
- [ ] Applicant submits APP-2026-002027 and confirms (waits on the applicant)

## Finance Officer (2026-12-10)
- [x] Finance Officer role created (view fees, verify payments, view applications, reports); no account holds it.
- [x] Payments visible to verify-payment holders within their regulators (0098, 0099; rollback `.lovable/reviews/payments/rollback-0098-0099.sql`).
- [ ] Owner: a Super Administrator assigns the role and the regulator to a staff account in Employee Management.
- [ ] Not verified in a signed-in Finance Officer browser session (needs the assigned account).
- [x] Finance sidebar section with Application Payments (data change; rollback `.lovable/reviews/payments/rollback-finance-menu-2026-12-10.sql`).
- [x] Payment review labels and list filter (`src/lib/paymentIssues.ts`, 11 tests).
- [ ] Finance menu, labels and filter not yet seen in a signed-in staff browser session.

- [ ] File-review rule (Word/Excel download only; others Preview + Download): built and checked with real files in the browser on the shared control and submitted-answers rows; signed-in upload → submit → staff review and an older submission still to be walked through with approved QA sessions (`.lovable/reviews/files/file-review-rule-2026-12-11.md`).

- [ ] Unfinished-application warning on New Application: built as a screen check with tests; signed-in check on the live screen and optional server-side refusal (needs database change approval) still open.

## Returns & prudential fixes (12)
- [x] Fix 1 — security hotfixes RET-09, RET-10, PRU-09, PRU-26 (migration 0100; note `.lovable/reviews/returns-prudential/fix-01-security-hotfixes.md`).
- [ ] Fix 1 — owner: run the mixed-role staff query against the app before accepting the draft.
- [ ] Fix 1 — institution submitter positive case needs a licensed synthetic institution.
- [ ] Fix 7 — reminders for the daily prudential action job (status marking already ships in Fix 1).
- [x] Fix 2 — returns data foundation RET-01, RET-02, PRU-32, RET-15/PRU-16 (migration 0101; note `.lovable/reviews/returns-prudential/fix-02-data-foundation.md`).
- [ ] Fix 2 — owner: decide the ratio metrics' effective dates (1 draft filing and 194 open periods end before 20 Aug 2026).
- [ ] Fix 2 — filing screen not checked in a browser (needs a licensed synthetic institution).
- [x] Fix 8 — prudential assessments and risk of record (migrations 0107–0109; note `.lovable/reviews/returns-prudential/fix-08-assessments-risk-of-record.md`).
- [ ] Fix 8 — owner: run Section 0 of `verify-fix08.sql` against the app before accepting.
- [ ] Fix 9 — prudential thresholds PRU-14, PRU-29: plan approved; migration drafted but NOT applied; see `.lovable/reviews/returns-prudential/fix-09-handover.md` for what remains.
- [ ] Fix 4 — review note still unwritten.
- [ ] Fixes 10–12 — waiting for the user's instructions.

- [x] Fix 10 — group consolidation PRU-21: built and verified in the draft (0110, 0111); review note `.lovable/reviews/returns-prudential/fix-10-group-consolidation.md`. Owner to run Section 0 of `verify-fix10.sql` against the app before accepting.
- [ ] Fix 11 — PFMI assessments PRU-24: server change 0112 applied and server-checked in the draft; screen built; browser check and paperwork NOT finished — see `.lovable/reviews/returns-prudential/fix-11-handover.md`.

- [x] Upload format rule across all upload fields (screen checks only by owner decision; note `.lovable/reviews/files/upload-format-rule-2026-12-14.md`).
- [ ] Upload format rule — signed-in check of the listed screens, including save-and-reopen of a draft.

## Offline payment reference validation (2026-12-14)
- [x] Method-based Reference / cheque number checks on Record offline payment (screen), duplicate message under the field.
- [x] Server format rules: not added — user chose screen check only (2026-12-14).
- [ ] Signed-in check: declare with a valid reference and confirm Pending Finance verification; duplicate refusal — waits on a synthetic applicant session.

## Inline form validation (2026-12-14)
- [x] Remove the oversized validation popup; preserve individual field messages, blocking and first-invalid-field focus.
- [x] 28 regression tests passed; browser-control check confirms inline cell warnings, focus, blocked Next/Submit and correction without any validation popup.
- [ ] Signed-in applicant verification — waits on an approved existing synthetic applicant session.

## Simple inline validation wording (2026-12-14)
- [x] Remove row numbers from table validation messages; retain meaningful period labels, individual cell warnings and no validation popup.
- [x] 28 tests passed; build OK. Browser shared-renderer check verifies shorter messages, first-cell focus, Next/Submit blocking and independent correction with no validation popup. Exact signed-in applicant form remains unverified; no records changed.

## Common Next validation notice (2026-12-14)
- [x] Owner clarification: blocked Next shows one short common popup, no detailed field list; preserve inline cell messages and focus. Submit unchanged.
- [x] 28 tests passed; build OK. Browser check confirms one common Next popup (repeated clicks do not stack), inline cell warnings, focus, corrections and unchanged Submit. Exact signed-in applicant form remains unverified; no records changed.

## Exact-cell validation highlighting (2026-12-14)
- [x] Add visible invalid-cell backgrounds and borders using each cell error, including select controls; preserve cell messages, focus and common Next notice.
- [x] 42 related tests passed; build OK. Browser verifies only the last two empty cells have invalid borders/backgrounds, complete cells are unmarked, Next/Submit focus the missing Deposits cell, and correcting it clears only its highlight. Screenshot inspected; no records written. Exact signed-in applicant form remains unverified.

- Exact-cell code-read caller audit: `.lovable/reviews/forms/exact-cell-highlighting-2026-12-14.md`; separate read-only review/registration paths checked, no other projection input renderer found.

## Submitted or paid application restrictions (2026-12-14)
- [x] Centralised applicant Edit/Cancel eligibility across lists, details, dashboards and direct form URLs; preserve corrections, outstanding payments and final submission.
- [x] Server restrictions applied in 0114/0115 to governed saves, cancellation, draft deletion and application-linked form/document writes. No business records changed; payment and trusted submission/approval bookkeeping preserved.
- [x] 144 targeted tests passed; build OK. Browser verifies all five edit entry points, paid completion link, draft and correction gate states using isolated mocked responses; three unauthenticated live RPCs refused. No positive live write performed. Evidence: `.lovable/reviews/applications/submitted-paid-restrictions-2026-12-14.md`.
- [ ] Signed-in live draft/cancel/submit/offline verification/correction/receipt/withdrawal regression journeys need an approved existing synthetic applicant/officer session. Do not use genuine records, create replacement accounts, publish or send emails.
- [x] Owner confirmed official withdrawal stays available separately from direct Edit/Cancel (2026-12-14).

## Pending Primary User after licence issue (plan approved 2026-12-14)
- [x] Migration 0116 (numbered 0114 before the draft update), licence issue step, recipient rule, screens, tests, rules and notes (`.lovable/reviews/licensing/primary-user-required-2026-12-14.md`).
- [x] Browser: tab link, notice on Web Users (institution page and Entity 360), create Primary User from Web Users.
- [x] Browser: two licences issued end to end (applicant unchanged, one notification each, Licence page notice, approval dialog notice, queue retry adds nothing); Primary User rule follows one server check; Licensee Web Users uses it.
- [ ] Renewal raises nothing: unverified in the browser (no renewal service configured; licence inside validity). Source-check test only.
- [ ] Owner decision: fallback administrator reached "Access Denied" from the notification link (institution page needs licence management access).
- [ ] Defect (pre-existing, needs database change approval): a new licence always gets 365 days; sector validity rules apply only at renewal.
- [ ] Separate item: 11 tests failing before this draft too (Form Builder 7, Master Configuration 1, export safety 1, action coverage 1, permission catalogue 1).
- [ ] My Licences shows dates as 12/14/2026 instead of yyyy-mm-dd.
- [ ] Follow-up (separate): read-only staff list of institutions without a Primary User.

- 2026-12-14 Applicant status consistency: done in code (one stage reading for list, dashboard, timeline, detail; "Submit Application" after payment; staff "In Progress (Not Submitted)"). Open: signed-in applicant click-through; dashboard card links still open lists filtered by raw status (needs owner yes for a server filter change).

## Payment and review page clarity (2026-12-14)
- [x] Replace oversized/full-width desktop payment and review buttons with compact controls; preserve all payment, review, submit and cancel behaviour.
- [x] Add plain-language fee/payment labels and contextual next-step guidance; keep mobile actions readable without horizontal overflow.
- [x] 34 focused tests passed; isolated real-component browser checks passed for paid and unpaid desktop states and mobile, including Review & Submit activation. No real records changed. Evidence: `.lovable/reviews/applications/payment-review-layout-2026-12-14.md`.
- [ ] Genuine signed-in applicant click-through not performed; no genuine account or application record used.

## Unassigned sector master data (2026-12-14)
- [x] Remove sector regulator dropdown/column; new sector creation/import is unassigned; older associations preserved on edit.
- [x] Sector/sub-sector/category master reads ignore Working Regulator; parent relationships and Services scope stay unchanged.
- [x] 23 focused/governed-save tests passed; isolated desktop/mobile browser checks passed for sector creation/import/edit, sub-sector/category add/edit, parent columns, read-only permissions and read failures; build OK.
- [ ] Real signed-in save journey not performed: no approved existing synthetic session used, and no real records changed. Evidence: `.lovable/reviews/sector-master-data-2026-12-14.md`.

## Missing password eye controls (2026-12-15)
- [x] Add independent show/hide controls to registration, Change Password and web-user creation; preserve existing login/reset/profile controls and validation.
- [x] 14 focused tests passed; live registration browser checks verified mouse/keyboard toggles, independent values and in-field eye positioning on desktop/mobile. No accounts created or passwords saved; signed-in Change Password/web-user creation screens were not browser-tested.

## Published policy content in registration and submission (2026-12-15)
- [x] Shared consent tick box and policy popup (latest published version, version number, date) on registration and every Review & Submit; duplicate Terms/Privacy declarations no longer asked twice.
- [ ] Consent history record and server-side refusal: not approved (owner asked only for published content to show); needs an explicit yes for a database change.
- [ ] CKEditor 5 built and checked; stays inactive until the owner supplies the licence key (`src/lib/ckeditorLicense.ts`).
- [ ] Signed-in applicant click-through of registration and submission with consent not performed.

## Real Estate approval workflow (2026-12-17)
- [x] Workflow created and published (officer review → final approval); APP-2026-002050 placed at step 1. Evidence: `.lovable/reviews/workflows/real-estate-workflow-2026-12-17.md`.
- [ ] Owner to approve both steps from the application's Review tab; licence readiness checks at final approval not yet exercised.

## Registration policy links (2026-12-18)
- [x] Registration Terms & Conditions and Privacy Policy open their managed public pages in new tabs; application review retains policy modals and all consent checks.
- [x] 15 focused policy tests passed; signed-out browser verified both actual policy tabs, retained typed name and unchanged checked/unchecked consent. Browser-only shortened registration configuration avoided OTP and submission; live configuration and records unchanged. Application modal regression covered by tests, not a signed-in browser journey.

## Emerald Isle Realty Ltd. presentation (2026-12-18) — plan `.lovable/plan/emerald-isle-realty-ltd-presentation-readiness-2026-12-18.md`
- [ ] Pre-checks: email suppression, scheduled processes, operational reporting impact, test persona permissions.
- [ ] Review developer application + quarterly return forms; one consolidated shared-configuration request.
- [ ] Application APP-2026-002051 → payment → approval → licence (reuse REG-2026-000221).
- [ ] Web users + licensee portal; Fit & Proper; Returns; Prudential; AML/CFT (company-only exception); Reports/dashboards; Entity 360.
- [ ] Rehearsal on olras.mishainfotech.com; script, readiness matrix, internal inventory with rollback. One consolidated publishing request if needed.

## APP-2026-002051 developer form reassociation — 2026-12-18
- [x] Explicitly approved one-application correction: developer assignment and pending requirement now agree with existing V2.0 display reference; eight sections confirmed. Original values, guarded correction and safe rollback recorded in `.lovable/reviews/demo/emerald-isle-2026-12-18/04-developer-form-reassociation.md` and companion SQL.
- [x] Transaction and read-back verified unchanged application data/other assignments, no duplicate, no saved responses and no submission. No shared configuration or deployment change.
- [ ] Published-site filling/read-only/reload check requires authorized Mary Ryan session. Requester's actual website session has no access to this application; no permission bypass used. Applicant password unavailable to browser environment.

## Applicant post-submission navigation — 2026-12-18
- [x] Share immediate replace-navigation to Applications across New Application (including renewal), Application Forms, Post-Licence Forms and applicant Detail Submit/Resubmit; refresh list/dashboard after leaving the edit gate. Failed submissions and staff review stay unchanged.
- [x] 55 focused submission/permission/read-only regressions passed; build OK. Isolated Chromium exercise of the real shared navigation passed success, failed submission and Back-history checks, with no retained records.
- [ ] Full signed-in application submission on the published website remains unverified; publishing requires separate owner approval. No application, payment, workflow or permission records changed.

## Internal application Current Step — 2026-12-18
- [x] Restore internal-only Current Step, preserve staff deep links during audience loading, and explain unavailable review actions without changing eligibility.
- [x] 81 focused tests and build checks passed; actual applicant View/direct-link browser check passed, isolated internal tab/closed-state check passed. Shared application/registration panel now uses canonical internal audience. No records or permissions changed.
- [ ] Full genuine staff approval journey remains unverified: available session is external; no decisions were executed. APP-2026-002051 is unsubmitted and correctly has no review action.
- [ ] Publishing waits for separate owner approval.

## Emerald Isle post-licence preparation — 2026-12-18 (plan `.lovable/plan/emerald-isle-realty-ltd-post-licence-presentation-preparatio-2026-12-18.md`)
- [x] Portal users: Aisha Greenaway-Cole (Primary), Janelle Osborne (Secondary); sign-in, licence, institution, returns pages checked on the website.
- [x] 2026-Q4 return FIL-2026-000001-08db filed and accepted through both approval levels.
- [x] Fit & Proper: four individuals, roles and submitted declarations.
- [ ] Fit & Proper decisions (owner answer 08:27 UTC): governed workflow, no screening or AI calls, no invented screening results; supervisor override only with exact reason; maker-checker kept; verify in Entity 360 and reports.
- [ ] Prudential: assessment/rating, examination, finding, corrective action, follow-up.
- [ ] AML/CFT (company-only exception): perimeter, assessment via engine, purchaser scenarios, examination, finding, remediation.
- [ ] Reports, dashboards, Entity 360 check; rehearsal; demonstration guide; inventory in `.lovable/reviews/demo/emerald-isle-2026-12-18/05-post-licence-inventory.md`.
- [ ] AML/CFT applicability for Emerald Isle (owner approved 08:37 UTC): run `supervisory_domain_perimeter_set` once as the signed-in Certification Super Admin, Emerald Isle only; record original state (no row), new id, rollback; verify in data and AML screens. Freeze otherwise unchanged.
- [ ] AML/CFT risk assessment (owner 08:45 UTC): investigate regulator resolution (sector/entity/licence/AML levels); use an entity-specific route for Emerald Isle only if the system supports one; never assign Real estate to FSRA, no shared/global changes; otherwise report root cause, proposed fix and impact. Continue AML examinations/findings/remediation where supported.
- [x] Fit & Proper decisions (4) and Aisha's condition — done 08:29 UTC
- [x] Prudential assessment approved and published; examination EXM-2026-00030 with finding SF-PRU-2026-00398 and corrective action RA-2026-00342
- [x] AML/CFT applicability recorded for Emerald Isle (44dc4d53)
- [ ] AML/CFT risk assessment, examination, findings — blocked: waits on owner approval of a rule change (use the licence's regulator when the sector has none) or another owner decision
- [x] Live-site rehearsal as staff: Entity 360, reports, dashboards (gaps listed in the demo guide)

## Real Estate annual return and empty-return rule — 2026-12-18 (plan `.lovable/plan/real-estate-annual-return-corrected-quarterly-return-and-blo-2026-12-18.md`)
- [x] Server refuses returns with blank mandatory fields (live); proved on the website with an empty annual draft.
- [x] Quarterly form V3.0 and new annual form V1.0 published from Form Management.
- [x] Annual return set up and assigned to Emerald Isle only (owner answer); 2026 period created.
- [x] FIL-2026-000002-993c filled, submitted, approved at two levels, accepted; answers visible to three staff roles; Entity 360 lists both filings.
- [ ] Screen part of the rule ("Mark form complete" checks all sections) is in preview only: owner declined publishing; waits on publishing approval.
- [ ] Quarterly V3.0 not yet filled end to end: waits on the next quarterly period.

## Module 04 — Pre-licensing & new licence, 2026-12-22 (open cases: T04-01-B/C, T04-03-B, T04-04-C, T04-05-A, T04-06-A/B/C, T04-07-A/B/C)
- [x] T04-01-B/C draft negatives and persistence run on APP-2026-002063 (c.baptiste); fixes: Proceed to Forms needed two clicks (ApplicationEditGate), server accepted duplicate/invalid new applications (0193), technical refusal wording (applicationDraftErrors), AI assessment never started after submission (generate-application-ai-assessment + verify-and-submit), fee prerequisite gave wrong reason (0194).
- [x] Owner approved 06:46 UTC: add a settings screen for licence prerequisites (fee / Fit & Proper / conditions applicability per regulator, sector, category) for administrators with settings rights only; needs table privileges for signed-in users (row rules already restrict).
- [x] T04-07 AI assessment: analyst decision server rules + server audit, negatives, persistence.
- [x] T04-03-B scrutiny/correction negatives; T04-04-C gate before Finance verification; T04-05-A licence + conditions in registry and portal.
- [x] T04-06-A/B/C rejection and withdrawal (needs Reject on a QA workflow step), appeal eligibility.
- [x] Workbook v10, tracker, report PDF, commit.
- Open after the run: DEF-E3-149 (reviewer remark readable in the applicant's own record; owner 2026-12-22: leave as it is), DEF-E3-150 (minor screen items), APP-2026-002059 AI assessment still pending (pre-fix record).

## Modules 10–11 refresh reconciliation — 2026-12-22 07:42 UTC
- [x] Restore all draft-only work using the draft reconciliation tool; preserve both tracker/roadmap sections.
- [x] Preserve app migrations 0000–0198 byte-exact; relocate draft changes to 0199–0211 and reconcile journal timestamps/snapshot links.
- [x] Check recent main/draft SQL and frontend overlaps; no conflicting definitions or shared frontend edits.
- [ ] Latest journal replay confirmation is pending the platform; database newest applied timestamp remains 1797923824564. No acceptance or publication.

## Module 09 — Returns & regulatory obligations, 2026-12-22 (20 open cases: all but T09-02-B)
- [x] Set up a QA-B1 return (definition, form, checks, applicability rule) through the configuration screens — T09-01-A/B/C.
- [x] Obligation and reporting periods for a QA-B1 institution — T09-02-A/C.
- [x] Filing: save, validate, declaration, submit; negatives; persistence — T09-03-A/B/C.
- [x] Reviewer request, institution correction, resubmission, versions — T09-04-A/B/C.
- [x] Overdue sweep: reminder, breach, escalation once — T09-05-A/B/C.
- [x] Amendment and extension requests and decisions — T09-06-A/B/C.
- [x] Field-to-metric mapping, ratios and lineage — T09-07-A/B/C.
- [x] Workbook v11, tracker, status report, commit.
- [x] Owner decision 08:48 UTC: refuse submission of a return that has no form (every route: institution submit, validation, resubmission, review acceptance, upload/legacy paths). Save to memory.
- [x] Return setup fixes (0212): returns staff can pick return forms; plain messages for duplicate code etc.; screen wiring + test.
- [x] Owner approved 09:03 UTC: Currency settings lets administrators with settings rights choose a regulator and set its base and reporting currency (new regulators had no currency setup and no screen).
- [x] Monthly returns: New Return period picker (done, verify by filing); plain message when a return cannot be started.

- Owner decision (2026-12-22): regulator staff with return filing rights keep submitting on an institution's behalf — no change; list as an open item in the Module 09 report.

- QA access change (2026-12-22, temporary): Soufriere Credit Services Ltd assigned to the Returns Officer for Regulatory Returns via Operating Structure → Sector Coverage → Entity ownership; remove when Module 09 testing ends.

- Owner approval (2026-12-22): run the overdue check for today now; one reminder email to entity_ppoc@mishainfotech.com accepted. Done.

- Module 09 completion: 21/21 scenario cases checked in QA-B1; 45 regression tests passed. Fresh overdue notice reached institution; day-30 escalation read in prudential list. Temporary Regulatory Returns assignment ended through admin screen. Known limits and non-blocking issues recorded in report.

## Module 08 — Fees, payments & reconciliation, 2026-12-22 (14 open cases: all but T08-02-B)
- [x] Test personas: applicant c.baptiste, Finance verifier qa-m04-finverify, two QA-B1 fee officers (maker, reviewer) with a QA fee-operations role.
- [x] Fee assessment: new, renewal, variation; version kept after a fee change; negatives; persistence — T08-01-A/B/C.
- [x] Payment and receipt: offline payment, Finance verification, receipt/invoice, repeat-safe; persistence — T08-02-A/C.
- [x] Reconciliation: statement match, mismatch, unknown, duplicate line; resolve; negatives; persistence — T08-03-A/B/C.
- [x] Waiver and refund: request, independent decision, execution, ledger and gate; negatives; persistence — T08-04-A/B/C.
- [x] Owner approved 10:00 UTC: read-only unpaid-fees-by-age and totals-per-currency view under Fee Management, limited to each officer's regulators — T08-05-A/B/C.
- [x] Check and fix: financial decisions limited to the officer's regulators; totals function open to any signed-in user; duplicate statement lines.
- [x] Workbook v12, report, tracker, commit.
- [x] Independent review: two high findings (waiver list, financial record and fee recording open across regulators) fixed and retested — changes 0228, 0229.
- [x] Owner decided 10:50 UTC: Currency & Exchange Rates page stays for staff with settings access.
- [ ] Waiting on the owner: DEF-E3-183 (fee amounts editable across regulators), DEF-E3-185 (statement lines can match unconfirmed payments), DEF-E3-186 (Super Administrator deciding own refund or rate).
- [ ] Waiting on a free QA applicant: re-read the waiver line on the new-application payment step (DEF-E3-179).

## Modules 12–13 — accelerated functional completion, 2026-12-22 (plan approved 08:12 UTC; target 150 min, max 180)
Owner instructions: Prudential risk-of-record only (no AML, freeze untouched); setup ≤15 min; one shared dataset, plan→examination journey; priority scope approval, information requests, thematic reviews, closure; check latest main migration number before adding (0212 not assumed); save after each feature group; last 25 min for regression, report, migration reconciliation; no pause between groups; 7 passed cases not restarted.
- [x] Setup done: QA email hold in place; 20 harness institutions (Windward, Coral Harbour, Meridian used; Old Road under QA-B1); m1213-* accounts (pa1, pa2, ps1-3, ex1-2, is1-2, oos, ro, inst1-2); 88 accepted returns; Prudential ratings published on screen (Windward 4, Coral 3, Meridian 2). Fixtures: /mnt/documents/.lovable/qa-fixtures/12-14. Fixed: component rating selection wiped before save (CamelsComponentsPanel).
- [ ] T12-01-A/B/C annual plan (DEF-E3-81, -83).
- [x] T12-02-A/B/C off-site review.
- [ ] T12-03-A/B/C thematic programme.
- [ ] T12-04-A/B/C plan changes.
- [ ] T12-05-A/B/C calendar and follow-up.
- [ ] T13-01-A scope approval (DEF-E3-55, -64, -76).
- [ ] T13-02-A/C team and work programme.
- [ ] T13-03-A/B/C information request and response (DEF-E3-51).
- [ ] T13-05-B/C exit meeting.
- [ ] T13-06-A/B/C closure (DEF-E3-60, -62, -69).
- [ ] Regression, workbook v11, tracker, checkpoint, consolidated report, commit.

**PARKED again at user's request (credit check-in), 2026-12-22 ~09:05 UTC. Workbook, tracker and report NOT yet updated.**
Browser-verified in this run (results to be written into workbook v11): T12-01-A/B/C, T12-04-A/B/C, T12-05-A/B/C (plans SP-2026-00001 for 2027 and SP-2026-00002 for 2026), T13-01-A, T13-02-A/C (EXM-2026-00003 Coral Harbour, opened from the plan).
Not finished: T13-03-A/B/C (request RFI-001 sent, RFI-002 draft; institution response NOT yet seen working - 0217 just applied, rerun `t13b.py respond verify`), T13-05-B/C, T13-06-A/B/C, T12-02 (use EXM-2026-00002 Meridian offsite review), T12-03 thematic (not started).
Migrations in this draft: 0212-0217 (undo files in .lovable/reviews/m12-m13-2026-12-22/sql; 0212 undo still to write). Main was at 0211 when checked.
Known points: EXM-2026-00001 (Windward) scope was approved by an out-of-scope officer through a refusal test before fix 0216 - keep as defect evidence, cancel it through the screen, do not use for PASS. Plan record "Approve plan" button is shown to officers who cannot approve (server refuses). Team member picker lists institution users and out-of-scope staff (server refuses).
Next: 1) t13b.py respond verify; 2) fieldwork, workpaper, finding, exit meeting negatives, reports, closure gates on EXM-2026-00003; 3) T12-02 on EXM-2026-00002; 4) T12-03; 5) tests, build, workbook v11, tracker, 33-case report.
Browser harness: .lovable/reviews/m12-m13-2026-12-22/harness (copy to /tmp/browser/m1213; lib.py needs the chromium 1255 executable_path).

**PARKED a third time at user's request (credit check-in), 2026-12-22 ~10:00 UTC. Workbook, tracker and report still NOT updated.**
Browser-verified in this run: T13-03-A/B/C (institution answers request with documents, officer partial/full receipt, isolation), T13-05-B/C (exit meeting refusals, reload, second user), T13-06-A/B/C (EXM-2026-00003 closed after final report, hidden confidential draft finding, missing follow-up and unsent request each refused; follow-up RA-2026-00001 stays open), T12-03-A/B/C (TR-2026-0002 closed by second officer; TR-2026-0001 kept as defect evidence - closed by a direct status change before fix 0224). T13-01-A evidence = EXM-2026-00003 only.
Not done: T12-02-A/B/C off-site review (EXM-2026-00002 Meridian still Planned; not started). Earlier "11 passed" was a miscount: 12 cases were listed (T12-01 x3, T12-04 x3, T12-05 x3, T13-01-A, T13-02-A/C).
Migrations added this run: 0218 (staff open response documents), 0219 (child records read/write scope), 0220 (finding responsible officer), 0221 (closed examination read-only), 0222 (team candidates), 0223 (thematic report independent approval), 0224 (thematic close needs approved closure), 0225 (closed thematic review read-only). Undo files e-l in .lovable/reviews/m12-m13-2026-12-22/sql; 0212 undo STILL missing.
Not browser-retested: plan "Approve plan" button hidden for non-approvers; team picker limited to eligible staff; closed thematic review refusing new findings (0225); closed examination refusing edits was retested.
Open observations: prudential supervisor role can start but not progress a thematic review (test supervisors given conduct_supervisor, fixture 15); thematic reviews readable by any market-conduct viewer regardless of regulator; no screen route to reopen a closed thematic review; institution notice for an information request not seen (RFI-001 was sent before 0217); examination overview counts 0 open corrective actions while RA-2026-00001 is open.
Next: 1) T12-02 on EXM-2026-00002; 2) retest the three unverified items; 3) 0212 undo; 4) tests, build, workbook v11, tracker, 33-case report.

**Final closure run, 2026-12-22 ~10:05–10:30 UTC — stopped at the user's credit check-in.**
- [x] T12-02-A/B/C off-site review on EXM-2026-00002 (Meridian), closed; finding SF-PRU-2026-00002, action RA-2026-00002.
- [x] Thematic scope (0226), single-role retest TR-2026-0003, open corrective action count, institution notice (in record), Approve plan hidden, team picker, closed review refuses findings.
- [x] Prudential finding read scope (0227, 0228). Undo files a (0212), m, n written. Workbook v12 and 33-case report in Files. 14 focused tests pass.
- [ ] NOT merge-ready: app already has 0212–0221; update draft from the app and renumber draft changes 0212–0228 to 0222–0238.
- [ ] Open: DEF-E3-185 (server allows final-report step with a draft finding lacking an action), DEF-E3-186 (institutions cannot open issued examination reports), no independent review, findings screens outside Modules 12–13 not rechecked after 0227/0228, drizzle/AGENTS.md rules for thematic scope and finding scope not yet written.

## Modules 12-13 final merge preparation (2026-12-22, in progress)
- [x] Draft updated from the app; all draft work restored and shared files reconciled (2026-12-22).
- [x] Renumber draft database changes 0212–0228 → 0226–0242; app migrations 0000–0225 preserved byte-exact. Historical undo scripts retained; mapping in .lovable/reviews/m12-m13-2026-12-22/refresh-reconciliation.md. Final workbook/report updates remain open.
- [x] Server rule: final-report step refused while a finding is in draft or lacks corrective action / management response
- [x] Institution users read officially issued examination reports of their own institution only
- [x] Institution information-request notice confirmed on screen (no real email)
- [x] Regression: findings and corrective actions under regulator-scope rules
- [x] Focused automated tests; build, typecheck, migration validation
- [x] Architecture notes, workbook v13, tracker, 33-case report, merge-readiness report
- Approved by owner: examiners authorised on an institution's examination may see its published risk rating read-only.
- Do not accept the draft.
- Merge-readiness run (2026-12-22): migrations 0243 (final-report prerequisites, institution issued reports) and 0244 (stage change needs institution responsibility, DEF-E3-187). Server tests `bun run verify:m1213` 21/21. The update from the app cleared the draft's data: m1213 accounts recreated, fixtures 01-14, 16, 17 re-applied (snapshot 02 forms failed to load, not needed); earlier evidence records (plans, EXM/TR from the 33-case run) are gone.
- [ ] Not rechecked: Entity 360 findings list and findings report under the finding scope rule; independent review.
- [ ] Owner to confirm: institutions see issued Final reports only (not the draft report circulated for management response).

## Additional Real Estate return (2026-12-22)
- [x] Create a separate published supplementary form, preserving original quarterly and annual forms.
- [x] Assign only to the owner's current institution and provide a completed-quarter period.
- [x] Verify New Return selection and draft form opening; leave answers and submission to the owner.

## Module 18 — Dashboards, reports & intelligence (2026-12-22)
- [x] All 18 cases PASS in QA-B1 scope (was 4 PASS, 1 Partial, 13 Not tested); workbook v15, report `OLRAS_Module_18_Test_Report_2026-12-22.pdf`
- [x] Fixed and retested DEF-E3-189 to -199, plus DEF-E3-47, -39b, -78; DEF-E3-73 closed by owner decision (names stay)
- [x] Migrations 0252–0256; functions run-scheduled-reports, generate-report, generate-supervisory-ai-analysis; rollbacks in `.lovable/reviews/reports/module18/`
- [x] Independent review: one High finding (AI reports hub) fixed with 0256
- [ ] Open, Low: DEF-E3-200 (schedule deletion not logged), DEF-E3-201 (fixed "$" in chart tooltips), DEF-E3-202 (browser-supplied briefing staleness key)
- [ ] Not checked: scheduled-report email delivery, a real AI provider outage, reports outside the QA reporting role's catalogue

## Modules 14–15 accelerated completion (2026-12-22, 3-hour window)
Owner decisions: finding issue needs independent approval; corrective-action verification/closure needs an independent authorised officer; screen and server both enforce permission and regulator scope; enforcement, penalty and appeal policies unchanged.
- [x] Preparation: email suppression, QA personas, prerequisite examination records
- [x] Module 14: 18 of 18 PASS (workbook v16)
- [ ] Module 15: 22 of 24 PASS. Open: T15-03-B (redress journey to be re-run fully on screen from outcome review; server rule fixed and refusals checked), T15-08-A (monetary penalty tracking - waits on an approved QA-B1 penalty currency)
- [x] Owner decisions 2026-12-22 built: enforcement publication needs independent authorisation; institutions see and answer their own enforcement notices; assigned investigator progresses own case; appeal status corrected; redress needs outcome review (server)
- [ ] Existing investigations stuck at opening: correction plan awaits owner review (.lovable/reviews/m14-m15-2026-12-22/investigation-open-status-correction-plan.md)
- [x] Tests (24 focused) and build clean; rollback scripts for every change
- [x] Migration reconciliation: draft changes renumbered 0257-0277 after the app's 0251-0256 (done in the draft update; integrity check clean)
- [ ] Workbook v15, tracker, defect register, consolidated Modules 14–15 report
- [x] Final preparation: draft updated from the app; changes 0257–0278 run cleanly on the rebuilt draft database; appeal deadline for staff, dedicated publication permission, institution rationale and dialog wording built (server-checked, not on screen)
- [x] T15-03-B and T15-08-A on screen — waits on re-creating the test complaints and enforcement cases removed by the update, and a QA-B1 currency setup
- [x] Publication permission assigned to the Enforcement Supervisor role only (change 0279)
- [x] Final targeted check: publication authorisation verified on screen (DEF-E3-223 cross-regulator gap fixed, change 0280); T15-08-A PASS with XCD in this draft only
- [x] T15-03-B on screen — waits on a test complaint at outcome review (needs its earlier journey steps)

## Module 17 — Documents & evidence platform (2026-12-23)
Owner decisions 09:03 UTC: built-in content check (not antivirus); Document Register stays with administrators only (DEF-E3-45 closed by decision); approved disposal hides the document and keeps the file.
- [x] File check: built-in content check started on upload, hourly safety run, retry by an authorised person, fail closed (DEF-E3-53 / G05 fixed); 246 waiting files checked — all passed, none held back
- [x] Access: register and detail follow institution scope and sensitivity; direct record reads follow the source right; holds/trail staff-only (DEF-E3-52 fixed)
- [x] Versions, fingerprints, classification, linking; stored versions cannot be rewritten or removed
- [x] Retention dates, legal hold, two-person disposal, reversal; file store refuses held-back, unchecked and disposed files
- [x] Outage rehearsal (external service unavailable) and recovery; storage outage by automated test only
- [x] Database changes 0303–0313; function file-scan-worker; rollback notes `.lovable/reviews/documents/module17/rollback-notes.md`
- [x] Temporary QA role grants removed (four accounts)
- [x] Workbook v22, tracker, Module 17 report
- [ ] Open: applicant-side upload screen not re-run; no independent review; registration files read through `registration-file-access` not checked against the file check; any internal staff can read file check metadata of all uploads (Low); no screen to switch the checking mode (Super Administrator command only)

# Partial + blocked run (23 Dec, 12:31 UTC, owner request)
- [x] T19-06-A/B/C: owner decided 12:33 UTC to keep them Blocked (no export supplied; no restore rehearsed).
- [x] Owner decision 12:33 UTC: tuning only, no larger server.
- [x] 0318/0319: Fit & Proper read rule answered once per request (Dashboard totals 1.1-1.5 s -> 0.2 s); 46 of 46 accounts identical; independent review clean.
- [ ] T19-07-A still Partial: one live run 20 of 20 within 3 s (12:45 UTC); three repeat runs ended in a live-service interruption (DEF-E3-309, database restarted 12:58:19 UTC). No more load runs on the live site at this server size without an owner decision.
- [x] Workbook v25 issued (362 of 369; no status change). Evidence EV-E3-M19-R5, .lovable/reviews/platform-ops/m19-run5/.
- [ ] Not done: Applications queue query tuning; cause of the restart.

## Modules 01–02 — policy governance and account lockout (2026-12-23, isolated draft, EV-E3-M0102-R1) — parked
- [x] T01-04-A/B/C run on a prudential policy (workbook v25: Module 01 18/18, 3 of them isolated draft)
- [x] Account lockout built and checked (0320, 0321, secure-sign-in)
- [ ] Observe the 15-minute lock expiry; follow an emailed reset link to unlock
- [ ] Rerun two-step sign-in and forced password change in the browser
- [ ] Consolidated report, functional tracker, rollback notes, AGENTS rule, independent review
- [ ] Owner decision: which role approves prudential policies (no role holds the right today)
- Notes: `.lovable/reviews/modules-01-02/2026-12-23/evidence.md`. Not merged or published.

## Module 06 manual test guide + Property Developers renewal (24 Dec 2026, owner request)
- [x] Guide for T06-01-A/B/C on LIC-2026-000175 (test institution user qa-m04-primary); fix table widths and the staff route to the licence, then issue.
- [x] Owner answer 06:10 UTC "Yes, submission only": create renewal service, form, fee and approval steps for Real Estate > Property Developers (LIC-2026-000171) through the admin screens. Final approval stays refused (owner decision 2026-12-21) - do not add a readiness exception.
- [x] Check on screen that LIC-2026-000171's institution user is offered the renewal; do not submit or approve anything on that licence.
- [x] Owner confirmed renewal fee XCD 100 for Property Developers (24 Dec 2026, 06:12 UTC).
- [x] Level 2 Approve switched off for the new renewal so final approval stays refused.
- [x] Owner decision 24 Dec 06:17 UTC (0324, tested with rollback): restore the limit - final approval of post-licence requests only for QA-B1 test services; enforce on the server for every path, test, then correct the guide.
- [ ] Not done: no full submission of the new form; the two institution users of LIC-2026-000171 were not signed in.

## Real Estate Variation (24 Dec 2026, owner request)
- [x] Add Property Developer Licence Variation service, published form and review workflow for LIC-2026-000171; retain final-approval refusal and existing roles.
- [x] Verify selection and form availability as the named Primary User; no application submission, licence mutation or payment.
- [x] Record setup and manual-test limits. No fee requested; existing fee configuration remains unchanged.

## Final approval on by default for post-licence requests (24 Dec 2026, 07:40 UTC, owner request)
- [x] 0325: limit removed; approved variation recorded on the same licence; unmapped services default to renewal/variation; no-fee services are free
- [x] Approve switched on at the last level of the Property Developer renewal and variation; form v1.1 without the "switched off" wording
- [x] Rehearsed on APP-2026-002074 (variation) and APP-2026-002073 (renewal), rolled back
- [x] On-screen approval check in QA-B1 (APP-2026-002075); found and fixed Submit staying off when a request has no fee (0326)
- [ ] Not covered: requests that change a register (address, name, directors, ownership, branch, surrender) are still refused where the form does not capture the exact register details

## Module 06 — T06-06 suspension and reinstatement, 2026-12-24
- [x] Owner decisions: suspended licences stay off the public register; staff record the company's response
- [x] Close the older direct status route; refuse dates that remove the response opportunity; attach a document to a response; refresh the licence page after a step
- [x] Run T06-06-A/B/C on LIC-2026-000168 on screen and record results
- [ ] Known limit: a suspension decided for a later date cannot be cancelled before that date

## Staff-sector responsibilities — approved 2026-12-24
- [x] Dependency inventory and before-change reproduction
- [x] Atomic sector additions/removals and open-work safeguard on all four routes (0324-0332; database tests pass)
- [ ] Administration screens and role-correct browser verification
- [ ] Application scope, assignment and dependent record boundaries
- [ ] Ended-function boundaries (AML unchanged), impact query
- [ ] 28 new scenarios, 63 regression cases, six supplementary checks — started; exact state in .lovable/reviews/staff-sectors/checkpoint-2026-12-24.md
- [x] Staff limited to their authorised regulators for applications (0333-0340; boundary tests pass)
- [x] Three clean licensing journeys; two failing database tests; three background access checks; address correction; registration reference
- [x] Institution, licence and Finance access; queue speed; missing-regulator notice; T01-04 rerun (0341-0344)
- [x] HIGH: another regulator's supervisor could approve and read a supervisory plan; same gap in examinations, ratings, enforcement and the activity log (0345-0349)
- [ ] Close demonstrated cases first, then the rest: .lovable/reviews/staff-sectors/results.md (one row per case)
- [ ] Order: evidence closure, T12/T13, scenarios 10-12 19 20 25 26 28, remaining cases, W-01 R-03 D-08 C-01 C-03 E-04, background checks, journeys retest
- [x] Portal rights, documents, complaints, investigations and My Work follow the right institution and regulator (0350-0354)
- [ ] HIGH: returns readable and submittable by another regulator's returns staff - restart point in .lovable/reviews/staff-sectors/checkpoint-2026-12-24d.md
- [ ] Combine the app's six newer database changes (numbers 0324-0329 clash) before any acceptance
- [ ] Independent review, migration/rollback verification, consolidated report
- [ ] Owner review of actual existing-staff impact (waits on owner's main-environment read)
- [x] Notices, files, register and activity log follow the record; renewal needs a second officer (0371-0378)
- [ ] Stopped at owner's request at 97 of 100: S10, S25, S26, then everything under NOT done in .lovable/reviews/staff-sectors/checkpoint-2026-12-24f.md

## Manual testing guide book — 31 December deadline (approved 26 Dec 2026)
- [ ] Give each staff test login responsibility for QA-B1, own area of work only, through the screens; keep a removal list
- [ ] Check/prepare starting records under QA-B1 for each module
- [ ] Check every screen the guide names; copy real field names and choices
- [ ] Write the guide (369 cases) and sample files pack; Monday's modules first (01, 05, 10, 12-15)
- [ ] Check the finished book; deliver as one Files collection
- [ ] Save Aarti's and Anisha's approved settings (session must be Rohit's); read back
- Team off 26-27 Dec; testing Mon 28 - Wed 30; AML/CFT stays frozen
