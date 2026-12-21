# Modules 10-11 isolated draft run - running checkpoint

Start 11:12 UTC, 21 Dec 2026. Limit 4 h (15:12 UTC). Draft: Isolated Workflow Readiness QA. Nothing accepted or published.

## Environment and fixtures (done 11:35)
- Safety: no scheduled jobs registered; QA addresses and unknown-origin email held by the dispatcher; no outside calls made.
- Packs applied: `db/snapshots/04` (supervisory set-up) and the prudential/PFMI rows of `05`. Not applied: 01, 02, 03.
- Institutions/returns: existing certification harness (`cert_v2_seed_universe`) - 20 institutions (ABC Prudential Authority), 91 filings (88 accepted), Verchilds group, Brimstone Payments. Ratios produced by `returns_calculate_metrics`; measurement catalogue start date moved to 2020-01-01 so 2024-2025 periods calculate.
- Fixture SQL kept outside the repo: `/mnt/documents/.lovable/qa-fixtures/01..03`. Staff: `m1011-<key>@qa.olras.invalid` (pa1, pa2 (QA-B1), ps1, ps2, pss, rs, ro, inst1, amlcfg, amlcfg2, amloff, amloff2, amlsen, amlsup, amlhead), shared certification password.
- Browser harness: `/tmp/browser/m1011` (lib.py, ex.py, sweep.py, golden.py, t1001a/b.py).

## Case status
| Case | Status | Evidence / note |
|---|---|---|
| T10-01-A | Partial | Formula EQUITY_ASSETS_RATIO defined on screen (rule v1); threshold "Capital Adequacy Ratio - Commercial Banks (min 12%)" warn 14 / breach 12, sector Commercial Bank, from 2025-01-01; sweep 11:38 new 2 breaches + 2 warnings; independent recomputation: 266 ratio values, 0 mismatches; 13 expected breach levels = 13 engine. Note: first use of the new formula on a newly submitted return not exercised. |
| T10-01-B | PASS | Refused: blank key, no breach value, warn below breach, between without upper, duplicate active (count stayed 18); formula blank / unknown code / illegal characters / self-reference / duplicate code refused; pa1, pa2, ro, inst1, pss 403 + access notice; signed-out 401. |
| T10-01-C | PASS | Reload keeps row; ps2 sees it; version history v1 "Effective 2025-01-01"; engine run log lists 3 runs; breach inbox reconciles with independent calculation. |

## Defects fixed
- DEF-M10-01 (0157): engine run log invisible to the officer who ran the sweep.
- DEF-M10-02 (0158): threshold save had no server validation (bands, sector, duplicate).
- DEF-M10-03 (0159 + form): no threshold could be created from the screen (start date missing); form gains sector, start date, optional return configuration.
- DEF-M10-04 (form): calculated measurement had no formula field on screen.

## Stopped at the user's request (credit check-in) - continuation point
- T10-02 in progress, NOT verified: change 0160 (governed rating-component save, checks, weighted component score) is applied; the set-up section on `/admin/prudential-taxonomy` (`RatingComponentsAdmin`) and the score line on the assessment (`CamelsComponentsPanel`) are written but have not been opened in the browser. No rating components exist yet; no assessment has been created.
- Next steps: (1) as ps1 create components on `/admin/prudential-taxonomy` with unequal weights; (2) as pa1 create an assessment for Windward Trust Bank from an accepted filing, rate components, check the score by hand, submit; ps1 review; ps2 approve; check risk of record; (3) T10-03 to T10-07, then T11-01 to T11-08.
- Not started: T10-02 to T10-07 (18 cases) and all 24 AML/CFT cases. Workbook and functional tracker not yet updated for this run.
- Open note on T10-01-A: the new formula's first use on a newly submitted return was not exercised.

## Resumed 11:49 UTC (remaining budget 3 h 31 min from 11:49)
| Case | Status | Evidence / note |
|---|---|---|
| T10-02-A | PASS | ps1 created 6 rating components on screen (weights 30/20/15/15/15/5 = 100). pa1 created PA-ASMT-760581ab for Windward Trust Bank from accepted return CV2-E03-2025-Q3 (picked from the new accepted-return list; 19 metric facts shown), rated all components; weighted score 2.50 = hand calculation (equal weights would give 2.83). pa1 submitted, ps1 reviewed, ps2 approved; "Published as risk of record v1 (current rating of the institution)"; entity list shows 3 - Fair. |
| T10-02-B | PASS | Refused: component weight 0 / 150 / blank label / duplicate code / -5 (server 400); pa1, ro, inst1, pss cannot save components (403), signed-out 401; incomplete assessment submit now refused by the server (ASSESSMENT_INCOMPLETE); author review/approve 403; reviewer approving own review refused (APPROVER_IS_REVIEWER); edit after submission refused; ro/inst1 Access Denied page, pss "not available". |
| T10-02-C | PASS | Reload and other users (pa1, ps1, ps2) see the same stages; ratings frozen after submission, "Finalised" after approval; risk of record v1 current, bound to accepted version c4687495; author, reviewer, approver are three different people. |

Defects fixed in T10-02: DEF-M10-05 no screen for rating components (0160 + set-up section); DEF-M10-06 accepted return could only be linked by typing an internal id (now a list of the institution's accepted returns); DEF-M10-07 Submit button hidden from the analyst who may submit (0161); DEF-M10-08 server accepted an incomplete assessment for review (0162). Fixture: second supervisor made alternate officer of the fixture institutions (04-second-supervisor-assignment.sql).
Low, open: the "Decision rationale" box is shown to a user who has no stage button.
| T10-03-A | PASS | rs accepted submitted return CV2-E02-2025-Q4 (Coral Harbour Bank) on the filing page; breaches raised at acceptance: capital 12.2 warn, NPL 6 warn, liquidity 13 breach, cost-income 76 breach = hand calculation from the reported figures. Monitoring run twice by ps1 with a reason: breaches new 0, carried forward 13, row counts unchanged (19 / 4) - no duplicates. ps1 escalated the liquidity breach: enforcement case ENF-2026-00003 opened and linked; pa1 acknowledged two warnings with a note. |
| T10-03-B | PASS | Refused: monitoring run without reason ("Record a reason of at least 10 characters"); acknowledgement note too short; escalation summary too short; analyst without case-opening permission gets 403 and no longer sees Escalate; second escalation of the same breach (BREACH_ALREADY_ESCALATED); breach cited for another institution; second acknowledgement; ro Access Denied on inbox and operations page; pa1/ro have no Accept button on the filing. |
| T10-03-C | PASS | ps2 and pa1 see the same four rows after reload (Open / Acknowledged x2 / Escalated with link); ps2 opens ENF-2026-00003 from the row; inbox totals Open 14, Acknowledged 2, Escalated 1; engine run list shows both manual runs. |

Defects fixed in T10-03: DEF-M10-09 escalation opened the case but could not link the breach (breach stayed Open; two orphan cases ENF-2026-00001/2 remain from before the fix) - 0163 records case and link together and refuses a second escalation; DEF-M10-10 Escalate shown to users the server refuses (button now follows the case-opening permission).
Note: an analyst (run_analytics) can start a manual monitoring run; the run is recorded with actor and reason. Not changed.
| T10-04-A | PASS | ps1 on the Verchilds group: added Sandy Point Merchant Bank as proportional member (60%), saved methodology v2 (GROSS_LOANS net of intra-group loans), recorded a 4,000,000 XCD loan Verchilds Securities -> Sandy Point for 2025-Q4, recalculated. Run 4: gross loans 736,000,000, eliminated 2,400,000 (4,000,000 x 60%), consolidated 733,600,000; NPL 3.8124%, capital 15.20%, liquidity 25.40%, cost-income 62.60%, total assets 1,150,000,000 - all equal to the hand calculation from the two members' reported figures. Large-exposure alert raised. |
| T10-04-B | PASS | Refused: same obligor and counterparty (Save disabled); negative amount (server check); duplicate member; blank period (PERIOD_REQUIRED); unknown group; signed-out 401; ro/inst1 Access Denied; pss and an analyst of another regulator cannot recalculate (GROUP_OUT_OF_SCOPE after fix); rule without exposure types flagged and nothing taken off; exposure in another currency not taken off, with a warning. |
| T10-04-C | PASS | ps2 after reload sees score, methodology v2, runs 1-5 with who computed each; methodology v1 kept inactive, v2 active; audit entries for member added, methodology versions and each recalculation. |

Defects fixed in T10-04: DEF-M10-11 member figures table showed blank member, metric and period; DEF-M10-12 exposure form showed XCD but saved another currency, so the exposure was silently not eliminated (form now saves the currency shown); DEF-M10-13 any prudential editor could change or recalculate a group outside their supervisory scope (0164); plain messages for negative amount and duplicate member.
Note: run 6 was a recalculation by ps2 through the governed command to confirm the fix did not lock out in-scope supervisors.

## Parked 12:27 UTC at the user's request (credit check-in) - continuation point
Used: 29 min (first session) + 38 min (11:49-12:27) = 67 min of 240. Remaining budget: 2 h 53 min.
Status: 12 PASS (T10-01-B/C, T10-02-A/B/C, T10-03-A/B/C, T10-04-A/B/C... see rows), T10-01-A Partial, 32 not run.
- T10-05 in progress, NOT verified: the governed stress-scenario commands exist but no screen did. A new screen `/prudential/stress-scenarios` (`src/pages/prudential/StressScenarios.tsx`, linked from Stress Indicators) is written: create scenario with shocks, submit, approve/return by another officer, retire, run on an institution's latest accepted return, before/after ratios, saved runs, "Recalculate and compare". It has not been opened in the browser. No scenario exists yet.
- Next steps: (1) ps1 creates scenario (e.g. TOTAL_CAPITAL -20%, LIQUID_ASSETS -30%) for ABC Prudential Authority, submits; ps1 approve refused (SAME_PERSON); ps2 approves; pa1 runs on Meridian Commercial Bank; hand-check shocked capital and liquidity ratios; re-run and "Recalculate and compare" give the same result; refusals (no shocks, shock on a ratio, unapproved run, ro/inst1). (2) T10-06 PFMI: operator register showed 0 operators to ps1 - check as pss and why Brimstone Payments is not listed. (3) T10-07 plan, action, institution response, review, closure. (4) T11-01..08. (5) T10-01-A closure: EQUITY_ASSETS_RATIO did not appear on the 2025-Q4 filings - check the formula's start date against the return period, then prove it on a return submitted through the institution portal.
- Not done: automated tests for 0157-0164, functional tracker, report workbook, 45-case report.
- Structure changes recorded this session: 0161 submit button permission, 0162 submit completeness, 0163 breach escalation link, 0164 group scope.
- Harness: /tmp/browser/m1011 (t1002*-t1004* scripts; lib.py toasts fixed). Fixtures: /mnt/documents/.lovable/qa-fixtures/01-04.

## Resumed 12:37 UTC (budget 173 min: Prudential to 13:17, AML/CFT to 14:57, closure to 15:30)
Decision recorded: group supervision regulator-scope restriction stays (0164).
Correction to the notes above: the fixture institutions are supervised by Saint Lucia Financial Services Regulatory Authority, not ABC Prudential Authority.
| Case | Status | Evidence / note |
|---|---|---|
| T10-05-A | PASS | ps1 created "Capital and liquidity shock 2026" (Total Regulatory Capital -20%, Liquid Assets -30%) for Saint Lucia FSRA on the new screen, submitted; ps2 approved; pa1 ran it on Meridian Commercial Bank's accepted return CV2-E01-2025-Q4. Result = hand calculation: capital 314,000,000 -> 251,200,000, ratio 15.70 -> 12.56 (RWA 2,000,000,000), outcome Within limit -> Warning (warn 14, breach 12); liquid assets 305,000,000 -> 213,500,000, ratio 30.50 -> 21.35; cost-income and NPL unchanged. |
| T10-05-B | PASS | Refused: no regulator, submit with no shocks, percent below -100, same amount twice, shock on a calculated ratio, own approval (SAME_PERSON), run of an unapproved scenario, retire without reason; pa1/pss cannot approve (403), ro/inst1 Access Denied and 403, signed-out 401; a scenario of another regulator is not offered for the institution. |
| T10-05-C | PASS | Run twice: runs #1 and #2 identical; "Recalculate and compare" = same result (pa1 and ps2 after reload); runs are immutable (write guard + immutable trigger); scenario row shows creator, submitter, approver; wrong-regulator scenario retired with reason by ps2. |
| T10-06-A | PASS | ps1 registered Brimstone Payments Limited as an E-money operator linked to its institution (PSO-2026-0001), started PFMI-2026-0001: 11 applicable principles (1,2,3,9,15,16,17,18,21,22,23) = applicability table for e-money. Rated 9 Observed, P17 Partly observed, P22 Not observed, submitted. ps2 approved: overall Not observed (= worst rating, hand check), operator level set, two supervisory actions opened and linked (PA-2026-000001 due 2027-03-21, PA-2026-000002 due 2027-01-20), shown on the assessment, the heat map and Prudential Actions. |
| T10-06-B | PASS | Refused: submit before all principles rated (button disabled + principles_not_assessed: 11), invalid score, principle outside the assessment, own approval (SAME_PERSON), edit after submission, return without reason, second approval; pa1 403, ro/inst1 Access Denied + 403, signed-out 401. |
| T10-06-C | PASS | After reload ps2 sees "Approved by Prudential Supervisor Two", follow-up list, heat map O/P/N per principle; submitter and approver are different people. |
| T10-07-A | PASS | ps1 created supervisory plan SP-2026-00001 for Windward Trust Bank from the institution record, submitted; ps2 approved; ps1 started it. ps1 issued action PA-2026-000003 (capital plan, high, due 2027-01-29). inst1 (Primary Representative of Windward) saw it, responded with narrative + PDF evidence -> Awaiting review. ps2 reviewed and accepted -> action Completed; institution sees it under Closed. ps1 completed the plan with a reason. |
| T10-07-B | PASS | Refused: own plan approval, return/complete without reason, complete before start, re-open after completion; pa1/ro/inst1 cannot approve (403), signed-out 401; response without text disabled; institution cannot review its own response; analyst and read-only officer cannot accept; response after closure refused (CLOSED); staff get an empty list from the institution routine. |
| T10-07-C | PASS | ps2 after reload: plan Completed with full history (created, submitted, approved, started, completed + reason); action lifecycle log and responses (entity response, supervisor review accepted by a different officer). |
| T10-01-A | Partial | Cause found: a formula created on screen starts on its creation date and is used only for return periods ending on or after that date; the screen had no start-date field (now added; rs set it to 2025-10-01 on screen, saved). Not proven on a new return: in this draft no return form field is bound to a measurement and the fixture capital return has no forms, so figures cannot be entered through the portal; a corrected version (v2 of CV2-E03-2025-Q4, now Correction requested) carries no reported figures. Needs: one return form with fields bound to Total Equity and Total Assets, then file and accept. |

Defects fixed 12:37-13:00: DEF-M10-14 institution users could not see supervisory actions issued to them (0165 scoped read routine + list switched to it; internal work items excluded - access widening for institutions, owner to confirm); DEF-M10-15 no start-date field for a measurement (field added).
Open, low: PFMI Approve/Return buttons are shown to the officer who submitted (server refuses); stress run summary shows the measurement code in "worsened"; PFMI wizard briefly lists all 23 principles while loading; supervisory plan and the issued action are not formally linked on the plan record; an empty scenario can be saved as a draft (submit refuses).
Fixtures added: 05 institution user link, 06 capital return 2026 periods, 07 obligation regulator. Draft filing FIL-2026-000009 (2026-Q3, no forms) left unsubmitted.
Prudential: 20 PASS, 1 Partial (T10-01-A). Next: AML/CFT T11-01.

## Parked ~13:08 UTC at the user's request (credit check-in) - continuation point
Used in this session: about 31 of 173 minutes (12:37-13:08). Remaining budget: about 142 minutes (AML/CFT about 91 of 100, closure 33).
Status: Prudential 20 PASS, 1 Partial (T10-01-A). AML/CFT 0 of 24 PASS (no case complete). Overall 20/45.

AML/CFT progress (T11-02 in progress, nothing marked PASS):
- Fixture 08: invented AML/CFT staff assigned to six example banks; their profiles moved to Saint Lucia FSRA.
- DEF-M11-01 fixed (screen only, no structure change): no screen recorded whether AML/CFT supervision applies to an institution, so no assessment could ever be started. New "Applicability" action on each row of /supervision/aml/entities (AmlApplicabilityDialog + AmlPerimeterRecord, calls the existing governed command). Verified in the browser: amlsup recorded Meridian and Windward as applicable and Tabernacle as not applicable; short basis disabled; officer has no form and gets 403; signed-out 401; Coral Harbour (no record) is refused at assessment start; Tabernacle is no longer offered.
- Programme package FSRA-AML-PROG-2026 v1.0 created on screen by amlcfg (Draft, id in /tmp/browser/m1011/r_prog.txt) with programme FULL_SCOPE (periodic, 12 months). Validation says: "A programme must allow at least one active trigger".
- Next steps: (1) add a trigger to FULL_SCOPE on the package page, submit, approve as a different officer (amlcfg2 or amlhead), activate; (2) amloff starts an assessment for Meridian -> closes T11-02; (3) T11-01 methodology governance on /admin/supervisory-methodology (not opened beyond the register); (4) policy components 0 rows: calculation/judgement policy must be authored through /admin/supervisory-policy-components and a policy profile before T11-04/05 (see e2e/cert-v2/aml.fixture.setup.ts and support/policyAuthoring.ts for the screen steps); (5) T11-03 to T11-08.
- Not done: automated tests for 0157-0165, orphan enforcement cases ENF-2026-00001/2, Fit & Proper regression check, functional tracker, workbook, 45-case report.

## AML/CFT progress 13:40 UTC (session 3, started 13:17)
- Main assessment: SUP-AML_CFT-2026-00005, Sandy Point Merchant Bank, id e76f126d-dfe3-4d8c-ae9e-5fc1f8d0f797 (harness /tmp/browser/m1011 b01-b14, golden_aml.py).
- Programme package FSRA-AML-PROG-2026 1.0 ACTIVE (maker amlcfg, approver amlhead). Fixture 09 gives the AML officer/senior/supervisor roles FSRA regulator scope.
- Sandy Point used because the Commercial Bank sector has no regulator, so the regulator-owned programme is not offered to those banks (parked observation, not changed).
- DEF-M11-02 fixed (0166): linked evidence not counted until an answer existed. DEF-M11-03 fixed (0167): calculation matched answers by repeated question code; Transaction Monitoring 73.17 -> 50.00. Golden: inherent 18.00 LOW, control 80.28 STRONG, residual LOW = hand calc (golden_aml.py).
- Override LOW -> MODERATE proposed by amloff, approved by amlsup; submitted, reviewer assigned, approved with publication deferred.
- Observations parked: user ids shown instead of names on review/override rows; unfiled document (no institution) can be cited as evidence; trigger upsert with same code overwrites instead of refusing; structured facts not defined by methodology v1.0 (T11-03 fact binding cannot be shown); active policy package binds no components.

## AML/CFT progress 13:50 UTC
- Assessment 1 (e76f126d, SUP-AML_CFT-2026-00005): approved by amlsup, published MODERATE (approved override over calculated LOW). Consequences recorded: plan SP-2026-00002, finding SF-AML-2026-00001, reassessment requirement (due 2027-06-30). Next review 2027-06-30 by schedule decision.
- DEF-M11-04 fixed (screen only): AML staff could not reach the risk monitoring record (institution page refused them); new Monitoring action on /supervision/aml/entities (AmlMonitoringDialog).
- Policy package FSRA-AML-CFT-POLICY 1.1 created by amlcfg, bound methodology v1.0 + calculation v1 + programme 1.0, approved and activated by amlhead; 1.0 superseded. Assessment 1 keeps 1.0 basis.
- Assessment 2 (5e37a4fa-35ad-4ee2-8d44-1b93292aae33, trigger REASSESSMENT, period 2026-07-01..2026-12-31) pinned to 1.1 with 3 components; working file being filled by b22.py (output o_b22.txt). Next: recalc, golden_aml.py, submit, approve+publish (amlsup), check movement/history, portfolio (T11-08), outcome evaluation.
- Observations parked: blank calculation draft v2 left on AML-CFT-RBA (cannot be copied from v1); package can be sent for review with nothing bound and bound while in review (approval still enforces completeness); past review date accepted in schedule decision; reassessment requirement not marked met by the new assessment; no SLA/response policy bound so deadlines and escalation are advisory only.

## Parked 13:57 UTC at the user's request (credit check-in) - continuation point
Used about 40 of 142 minutes (13:17-13:57). Remaining: AML/CFT about 70, T10-01-A 12, closure 20.

AML/CFT status (24): 15 PASS, 9 Partial, 0 not run.
- T11-01 A Partial (package version drafted, bound, independently approved, activated and it governs the new assessment; dimensions, weights and questions were not authored, blank calculation draft v2 left), B PASS, C PASS.
- T11-02 A Partial (programme configured and institution selected; no materiality rule is published), B PASS, C PASS.
- T11-03 A Partial (governed evidence with provenance; methodology v1.0 defines no structured facts, so fact/source binding not shown), B PASS, C Partial.
- T11-04 A PASS (golden: A1 inherent 18.00 LOW / control 80.28 STRONG / residual LOW; A2 75.00 HIGH / 27.50 WEAK / SEVERE = golden_aml.py), B PASS, C PASS.
- T11-05 A PASS (override LOW->MODERATE proposed by amloff, decided by amlsup; approval deferred then published; A2 published SEVERE, previous MODERATE kept in history), B PASS, C PASS.
- T11-06 A Partial (plan SP-2026-00002, finding SF-AML-2026-00001 and reassessment linked to the publication; no SLA or response policy bound, so deadlines and escalation not shown), B PASS, C PASS.
- T11-07 A Partial (reassessment required, started and published; prior rating retained until publication; next review 2027-06-30; changed-risk notice not verified), B Partial (a past review date was accepted), C PASS.
- T11-08 A Partial (portfolio shows 1 risk of record SEVERE, risk increased 1, open reassessment 0; open findings 0 vs overview 1; no completed action so no outcome evaluation), B PASS, C Partial (CSV export downloaded, not reconciled line by line).
Assessment 2: 5e37a4fa-35ad-4ee2-8d44-1b93292aae33 (SUP-AML_CFT-2026-00006), package 1.1, approved and published by amlsup.
Next: complete finding SF-AML-2026-00001 through its lifecycle and record an outcome evaluation (T11-08-A, T11-06-A); author SLA/response policy components via /admin/supervisory-policy-components (support/policyAuthoring.ts) if time; refuse past review date (T11-07-B); then T10-01-A, automated tests for 0157-0167, orphan cases, Fit & Proper check, tracker, workbook, 45-case report.
Further observations: prudential analyst with cross-domain view receives the AML portfolio from the server though the page is hidden; portfolio lists the institution recorded as not applicable; risk-of-record row holds no inherent/control rating; monitoring shows "No completed AML/CFT assessment" and "No assessment programme is bound" after publication.

## AML/CFT progress 14:16 UTC (session 4, started 14:03)
- Finding SF-AML-2026-00001: review (amloff) -> issued (amlsup) -> response recorded -> corrective action RA-2026-00001 escalated (overdue), progressed, validated EFFECTIVE (amlsup) -> closed (amlhead). Officer issue/close refused.
- Outcome evaluation a3c448c1 EFFECTIVE prepared amloff, approved amlsup. DEF-M11-05 fixed (0168): attached document was never recognised as evidence.
- DEF-M11-06/07 fixed (0169 + screens): past revised review date and past corrective-action target date refused. Review rescheduled to 2027-03-31.
- Portfolio access aligned: page now uses AmlPortfolioRoute (AML view or enterprise cross-domain view), same as server; rs/ro/inst1 refused on page, report and export.
- Portfolio reconciled: export 20 rows, 0 mismatches vs risk of record; screen totals = records.
- Now PASS: T11-06-A (pending SLA policy note), T11-07-A, T11-07-B, T11-08-A, T11-08-C. Remaining Partial: T11-01-A, T11-02-A, T11-03-A, T11-03-C, T10-01-A.
- Observations: escalation attention on RA-2026-00001 stays open after closure; consequence count stays 3 after two actions completed; no message is sent on a rating change (on-screen flags only); validation "Record" enabled before evidence linked.

## Progress 14:33 UTC
- Response policy FSRA-AML-RESP 1.0 and timing policy FSRA-AML-SLA 1.0 authored by amlcfg on screen, approved by amlhead. Package 1.2 (wrong methodology bound, superseded) then 1.3 (AML-CFT-RBA 1.0 + calc v1 + programme + RESP + SLA) approved and activated by amlhead.
- Assessment 4 b8095eae (SUP-AML_CFT-2026-00008) under 1.3: golden 75.00 HIGH / 27.50 WEAK / SEVERE; approved and published 14:30. Plan SP-2026-00003 recorded: "Required by policy" (RESP-SEVERE-PLAN), deadline 2027-01-20 running (SLA-PLAN-30). T11-06-A PASS.
- DEF-M11-08 OPEN (parked, AML policy design): package 1.2 bound methodology AML_TECH_CERT_METHOD 11, yet assessment SUP-AML_CFT-2026-00007 (643d6152, still draft) was created on AML-CFT-RBA 1.0 while its pinned basis names the other methodology. The package's methodology does not control creation and no check refuses the mismatch. T11-01-A stays Partial.
- T11-02-A, T11-03-A, T11-03-C stay Partial: applicable methodology defines no materiality rule or structured facts; AML-CFT-RBA 1.1 draft (70 questions, 87 facts) has no scoring policy.
- T10-01-A stays Partial: ratios are calculated at submission; CV2-E13-2025-Q4 accepted (4 ratios = hand calc) but was submitted before the formula. Resubmitting CV2-E03-2025-Q4 (inst1, correction answered 14:29) did not open: "Review & submit" does nothing and the page still lists an open request after the response. Expected 150/1250 = 12.00.
- Remaining: closure (tests, build, Fit & Proper check, tracker, workbook, report, numbering against the app).

## Closure 14:40 UTC
- Final: 39/45 PASS, 6 Partial (T10-01-A, T11-01-A, T11-01-C, T11-02-A, T11-03-A, T11-03-C). T11-01-C lowered to Partial because of DEF-M11-08.
- Tests: src/test/m10m11RulesMigration.test.ts (10 pass), scripts/verify-m10-m11-rules.sql (4 pass), Fit & Proper 8 files / 49 tests pass, five Fit & Proper pages open without errors.
- Files: OLRAS_Master_Certification-E3_v8.xlsx, FRD_Gap_Tracker_v7.xlsx, OLRAS_Modules_10_11_Report_2026-12-21.md, OLRAS_Modules_10_11_Migration_Reconciliation.md.
- Numbering: app at 0166 (commit 4bfcfe310); draft 0157-0169 must be renumbered after a refresh; 0165 overlaps functionally with the app's 0165.

## Parked 14:40 UTC at the user's request (credit check-in)
- Took the app's existing fix for returns without forms (EntityFilingWorkspace.tsx, identical to the app's copy). inst1 then accepted the declaration and resubmitted CV2-E03-2025-Q4: status UNDER_REVIEW.
- T10-01-A still Partial: after resubmission no Equity to Assets value is recorded for the new version (only v1 reported figures, 135,000,000 / 1,125,000,000, expected 12.00). Next: check whether version 2 carries reported values and why the calculation did not run on resubmission, then accept as rs and compare.
- Workbook v8 and report still describe the earlier state of DEF-M10-16 (submit step did not open); that part is now fixed, the missing ratio is the open point.
- Not started: DEF-M11-08 decision, methodology with facts and a materiality rule (T11-01-A/C, T11-02-A, T11-03-A/C).
