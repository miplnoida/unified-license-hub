# Steps (120 minutes in total)

## 1. Readiness (10 min)
- Apply yesterday's saved fixture files as they are (set-up pack, institutions and returns, QA staff and assignments, institution user link, 2026 capital return periods). Nothing is recreated, and nothing is added to the draft's permanent example data.
- Confirm sign-in for the maker, checker, officer, supervisor, returns officer and institution accounts, and that outgoing email is held.
- Compare the structure-change numbering with the app's latest saved version.

## 2. T10-01-A - ratio on a corrected return (20 min)
- Confirm the cause first: does the corrected version hold its reported figures, which formula version applies to the period, did the calculation run on resubmission.
- Fix the cause inside the existing submission and calculation pipeline; no separate calculation path, no hard-coded value, no direct write to results.
- Give the capital return a form with Total Equity and Total Assets bound to their measures, through the form screens.
- Institution user files 135,000,000 and 1,125,000,000; expected 12.00%. Returns officer reviews and accepts. Then correction requested, changed figures resubmitted, new version's ratio checked by hand.
- Check: value kept after reload, formula version and inputs recorded, earlier versions unchanged, no duplicate on a second submit or monitoring run, breach detection still works.
- Checkpoint.

## 3. DEF-M11-08 - one server rule (20 min)
- Confirm where the package is pinned and where the methodology is resolved, then make assessment creation use one server rule: methodology, approved policy package, calculation configuration and the pinned basis must agree, and the creation preview shows the same version.
- Refuse with a clear message when they disagree or when the methodology is missing, inactive, incompatible or ambiguous. Existing assessments keep their pinned versions.
- Checkpoint.

## 4. One governed AML/CFT configuration cycle (35 min) - T11-01-A/C, T11-02-A, T11-03-A/C
- Version 1: yesterday's approved methodology and package, used as the earlier version.
- Version 2, authored once on the normal screens by the maker: dimensions, weights and questions, a materiality rule, a small set of structured facts with data types and source mappings. One review, one independent approval, one publication; bound to one approved package with the existing calculation configuration.
- Checks during the cycle: maker cannot approve own work; unauthorised users cannot change the approved rule or version.
- One connected assessment journey under version 2: materiality decision, applicable and excluded requirements with recorded reasons, evidence upload, validated fact values, trail from question to fact to source, calculation checked by hand, independent approval, publication.
- A second assessment with the other materiality outcome, taken only as far as needed to show the different requirement set.
- Refusals: mismatched package at creation, missing mandatory fact, invalid value, another institution's evidence, another regulator's officer, another institution's user.
- Read back after reload and as a second authorised officer; an assessment started under version 1 still shows version 1.
- Checkpoint.

## 5. One mechanism for institutions' supervisory actions (15 min)
- Keep the scoped read routine as the only way an institution user reads actions; return the actions list rule to staff only with a new forward change.
- Institution users get only issued actions of their own institution: no internal work items, no unissued or cancelled actions, no internal review notes. The note returned with a review decision stays visible.
- Responding, response history and evidence must keep working for the institution; staff access and regulator separation unchanged.
- Prove in the browser and by direct server refusal: own institution, another institution, applicant, staff of another regulator, signed-out. Targeted retest of the action response journey.

## 6. Regression and closure (20 min)
- Automated tests for every changed rule; rule verification script; build and type check.
- Targeted confirmation only: AML/CFT scoring, maker and checker, publication, risk-of-record history; Prudential return acceptance and breach detection. Fit & Proper only if shared parts changed.
- Update the checkpoint and tracker, save a new workbook version, save all changes.
- One consolidated report with all 45 case IDs: previous and latest result, defect fixed, browser evidence, limits, structure changes, test results, with separate columns for "passed in this draft" and "passed in the app".
