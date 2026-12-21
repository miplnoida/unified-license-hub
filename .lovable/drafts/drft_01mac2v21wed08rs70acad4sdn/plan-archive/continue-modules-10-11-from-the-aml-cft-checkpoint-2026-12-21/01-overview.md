# Continue Modules 10-11 from the AML/CFT checkpoint

Status at the checkpoint: Prudential 20 PASS and 1 Partial (T10-01-A); AML/CFT 0 of 24; overall 20 of 45. Remaining budget: 142 minutes. No readiness check, no new fixtures for work already done, no rerun of passed cases.

## Decisions recorded from your note
- Institution users keep access to supervisory actions issued to their own institution only. I will verify that another institution's actions, internal work items, confidential notes and unpublished actions are refused by the server.
- The formula start-date field stays.
- Supervisor-controlled AML/CFT applicability stays, limited to the supervisor's regulator scope.

## Priority 1 - AML/CFT (110 minutes)
1. Finish the programme package already drafted: add a trigger, submit, approve as a different officer, activate.
2. Load the approved methodology, calculation and judgement policy definitions from the existing setup packs. Where set-up is itself an acceptance criterion (T11-01, T11-02), create, approve and publish it on screen.
3. Run one connected assessment for Meridian through the browser: start, evidence and facts, calculation, judgement and override, independent approval, publication, consequences, surveillance and reassessment, portfolio.
4. Check refusals and persistence alongside each step. Cases in order: T11-01 to T11-08, three each.
5. Checkpoint and save after each feature group. A fault that makes no progress in 10 minutes is parked.

No new risk policies and no redesign of AML/CFT behaviour.

## Priority 2 - T10-01-A (12 minutes)
Add a small separate return form with equity and assets fields in this draft, submit and accept a return through the normal workflow, and compare the new ratio with a hand calculation. Existing forms are not changed.

## Priority 3 - Regression and report (20 minutes)
- Automated tests for the nine structure changes and any new fixes.
- Confirm breach escalation leaves no orphan case.
- App check and type check.
- Fit and Proper spot check on shared changes.
- Update the tracker and workbook; deliver the 45-case report.

## Limits
Nothing in the main database, no real emails, no outside calls, no unrelated modules, nothing accepted or published. PASS only with browser evidence, saved results, correct figures and permission checks. Any case that falls short is reported as it stands.

## Technical details
- Programme package id: /tmp/browser/m1011/r_prog.txt; harness in /tmp/browser/m1011; staff accounts m1011-aml*@qa.olras.invalid.
- Policy authoring reference: e2e/cert-v2/aml.fixture.setup.ts, support/policyAuthoring.ts, scripts/demo/seed-aml-*.sql.
- Fixture files stay under /mnt/documents/.lovable/qa-fixtures/.
- Checkpoint: .lovable/reviews/m10-m11-checkpoint.md.
