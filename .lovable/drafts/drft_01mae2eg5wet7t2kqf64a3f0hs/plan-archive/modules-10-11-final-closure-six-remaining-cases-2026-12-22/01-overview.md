# Modules 10-11 final closure - six remaining cases

## Goal
Close T10-01-A, T11-01-A, T11-01-C, T11-02-A, T11-03-A and T11-03-C in this draft only, within a maximum of 120 minutes from approval, business functionality first. Target: Prudential 21/21 and AML/CFT 24/24. A case that cannot be completed is reported with its real status and exact blocker.

## What was checked before writing this plan
- Yesterday's work is in this draft: structure changes 0167-0179 are recorded, and the checkpoint, reconciliation note, rule test and rule verification script are present.
- This draft's data is empty: no institutions, returns, methodologies, assessments or supervisory actions, and one example account. Yesterday's records lived in the earlier draft and did not carry over.
- Yesterday's fixture set (nine files) is still saved in Files; yesterday's browser scripts are gone and will be rewritten only for the six cases.
- Institutions currently have two ways to read supervisory actions: an access rule on the actions list (0165) and a separate scoped read routine (0175) that the institution screen uses. The routine leaves out internal work items and cancelled actions; the access rule does not.
- A new AML/CFT assessment takes its methodology from the methodology resolver, which does not consult the approved policy package. This fits DEF-M11-08; the exact point where the package is pinned is confirmed in step 3.
- Ratios are calculated inside the return submission routine, for measures whose start date is on or before the period end and whose inputs the return collects. Why the corrected version got no value is not yet confirmed and is the first task of step 2.

## Boundaries
- This draft only. Nothing is accepted, merged, published or deployed; the app's data is not touched.
- No real emails, payments or outside calls. Test accounts use the held QA addresses.
- The AML/CFT certification freeze stays in force for the app. AML/CFT work happens only in this draft.
- No change to approved AML/CFT scoring formulas or business policies; no hard-coded results, thresholds or sector rules; independent approval is never bypassed.
- The 39 passed cases are not restarted; targeted regression only.
- Work runs without pausing for continuation. A defect with no progress in 10 minutes is checkpointed and the next independent item starts.
- AML/CFT work in this draft is owner-authorised (confirmed 2026-12-22).
