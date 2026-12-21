# Prudential Supervision and AML/CFT: 45 cases in this draft

Your approval note of 11:02 UTC is folded in below. This draft is still in plan mode, where nothing can be changed, so one click on Approve here is the only step left; execution then starts at once and runs without further stops or repeated approvals. The readiness check is already done.

## Your 12 adjustments, as applied

- Hard limit of 4 hours in total, with the last 30 minutes reserved for retesting, build check, saving and the 45-case report.
- Before any pack or account: email suppression, scheduled-job safety and outside-service restrictions are confirmed first.
- Only the packs Prudential and AML/CFT need are applied; unrelated modules are not set up.
- Authored configuration is reused, but where creating, approving or publishing configuration is itself a worksheet case, it is done through the application and preloaded configuration is never counted as PASS evidence.
- Test accounts, institutions, licences, accepted returns and test configuration stay in this draft only; the files holding them are kept outside the app's code, so they cannot travel with a later accept or deployment.
- Defects blocking several cases go first; 15 minutes without progress parks a defect until closure.
- Independent browser runs go in parallel where their records do not collide.
- No change to approved AML scoring policy, no weakened access rule, no skipped approval gate, no temporary workaround.
- A running checkpoint of all 45 cases is kept and updated after every group, so nothing is lost or repeated if a limit is reached.
- Fit & Proper stays unchanged; nothing is accepted, merged, published or deployed.

## Readiness check result (done, read-only)

| Area | Result |
|---|---|
| App, sign-in service, backend functions | Running and answering |
| Data structure | Present: 846 tables, 157 recorded structure changes, 3,900 routines |
| Governed routines (AML approval, publication, calculation, reassignment, access rules) | Present |
| File storage | 14 storage areas present, including evidence and return uploads |
| Scheduling and outbound-call components | Installed; whether scheduled jobs are registered could not be read from here and is verified first after approval |
| Accounts | Only the demo Super Administrator exists; no QA accounts |
| Regulators, sectors, forms, workflows | Present (6 regulators, 26 sectors, 232 forms, 18 workflows) |
| Prudential set-up (ratios, thresholds, rating components, stress scenarios, PFMI principles, group methods, payment-system operators) | Empty |
| AML set-up (methodology, policy profile, calculation configuration, programmes) | Empty; the prepared supervisory set-up pack has not been applied to this draft |
| Institutions, licences, accepted returns, reporting periods | Empty |
| Notification templates | Empty; the prepared pack has not been applied |

No essential structure or service is missing. The gap is example data and accounts only.

Starting status of the 45 cases in the report workbook: Prudential 1 PASS, 2 Partial, 18 Not tested; AML/CFT 24 Deferred/frozen.

## One decision carried by this approval

AML/CFT work is under the recorded certification freeze (no AML development or certification runs without a separate owner instruction). Your instruction authorises AML/CFT fixes and testing in this isolated draft only. Approving this plan records that as the instruction for this draft; the freeze on your app and the shared service stays exactly as it is, nothing is accepted or published, and AML-CLOSE-09 is not started. If you want AML left untouched, reject the plan and say so, and only the 21 Prudential cases will run.

## Step 1: Shared preparation (target 20 to 30 minutes)

1. Confirm email suppression, scheduled-job safety and that no outside service can be called.
2. Apply only the needed prepared packs: supervisory set-up (AML methodology) and the prudential part of the other-modules pack, plus master lists and notification templates only if those two depend on them. The forms and workflow pack is skipped unless a case proves to need it.
3. Add the minimum example data, once, for both modules:
   - One licensed bank with three accepted quarterly returns carrying known figures (capital, risk-weighted assets, liquid assets, liabilities, exposures).
   - Two related institutions forming a group with one intra-group exposure to eliminate.
   - One payment-system operator in scope for PFMI.
   - Invented staff on reserved QA addresses: analyst, assessor, reviewer, supervisor, AML officer, AML approver, one institution Primary User, one officer of another regulator.
4. Whatever is still empty after the packs (ratio formulas, rating components, stress scenarios, PFMI principles, AML programme and scoring configuration) is created through the administration screens as part of the A cases, because that configuration is itself under test.

Institutions, licences and accepted returns are placed as example data. Everything under test (calculations, assessments, approvals, breaches, actions, responses, publication) runs through the normal screens as signed-in users.

## Step 2: Prudential, 7 feature groups (target 80 to 90 minutes)

Each group runs A, B and C together on the same records.

| Cases | What is exercised |
|---|---|
| T10-01 | Ratio formulas, thresholds, bands, sector applicability; results compared with hand-calculated values |
| T10-02 | Financial assessment from accepted returns, rating components, scoring, evidence, independent approval, risk of record |
| T10-03 | Breach detection, findings, actions, no duplicate breach on a repeat run |
| T10-04 | Group consolidation, exposure rules, eliminations |
| T10-05 | Stress scenarios, capital and liquidity impact, saved assumptions, same result on re-run |
| T10-06 | PFMI assessment, applicability, evidence, approval, linked actions |
| T10-07 | Risk-based plan, action, institution response, independent review, closure |

Priority gaps first: rating components for the financial risk calculation, and the institution response plus reviewer evaluation in action closure.

## Step 3: AML/CFT, 8 feature groups (target 90 to 100 minutes)

| Cases | What is exercised |
|---|---|
| T11-01 | Methodology, dimensions, weights, questions, approval, publication, versions |
| T11-02 | Programme, materiality, applicability, assessment start |
| T11-03 | Evidence, source mappings, versioned facts, traceability |
| T11-04 | Inherent risk, controls, residual risk, scoring checked by hand, classification |
| T11-05 | Judgement, justified override, independent approval, published risk history |
| T11-06 | Risk-based actions, owners, deadlines, SLA, escalation |
| T11-07 | Surveillance, changed-risk alerts, reassessment, history preserved |
| T11-08 | Portfolio reporting, sector risk, effectiveness, reconciliation to records |

Existing AML rules are kept: scoring formulas, pinned policy versions, case-owner enforcement, separate judgement record, publication as the only way official risk changes. AML test records are created and calculated through the browser only.

## Step 4: Closure (maximum 30 minutes)

- Retest whatever a fix touched; targeted Fit & Proper regression for shared changes.
- Latest build check and the automated tests covering changed rules.
- Save all changes; update the functional tracker and deliver a new version of the report workbook.
- One consolidated table of all 45 test IDs with previous status, latest status, defect fixed, evidence and remaining issue, plus the totals, files changed, build and test results, and actual time.

## Working rules

- 10 to 12 minutes per group; a defect with no progress after 15 minutes is parked and revisited at closure.
- Smallest durable fix; shared faults fixed once and all affected cases retested.
- No hard-coded results, direct status edits, extra permissions or skipped approval gates.
- A case is PASS only when shown in the signed-in browser with saved records, access refusals and correct outcomes.
- Business-policy questions are collected into one request while other cases continue.
- If time runs out, completed work is saved with an exact continuation point.

## What approval means for your app

- All example data and test records stay in this draft and never reach your app.
- Structure changes made as fixes are recorded in this draft and would reach your app only if this draft is later accepted. Nothing is accepted, published or deployed here.
- Your app's data is not read or copied.

## Technical details

- Needed packs applied by hand, one transaction each: `db/snapshots/04` and the prudential rows of `05`; `03` and `01` only on a proven dependency.
- QA staff and fixture SQL (institutions, licences, group, operator, accepted returns) are kept outside the repository under `/mnt/documents/.lovable/qa-fixtures/` and applied with psql, so no fixture file is committed to this draft; `db/seed.sql` is not changed.
- Checkpoint of the 45 cases: `.lovable/reviews/m10-m11-checkpoint.md`, committed after each feature group; tasks tracked in `roadmap.md`.
- First post-approval checks: registered scheduled jobs, `notification_event_queue.qa_origin` stamping and `qa_identity_registry` entries for the new accounts, and pending recorded migrations.
- Fixes use `lov_database--migration` with a rollback file under `.lovable/reviews/`, plus a small test per changed rule.
- Browser runs use separate saved sessions per persona and run in parallel where records do not collide.
