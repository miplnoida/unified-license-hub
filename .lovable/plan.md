# E3 functional execution (retests 3–10, Batches A–D)

The project is in plan mode, so testing can't run yet. Approve this to switch to build mode, and testing starts right away with no more planning rounds.

## Order of execution
1. Retest 3: duplicate scoring with mapped rules on and off, using QA complaints only. Watch dispatches and confirm zero external emails.
2. Retests 4–10: application correction and resubmission, fee assessment, returns (validation, due dates, data, comments, requests), appeal events, Communications/Entity 360/Fit & Proper, form preview, and workflow publish/version/route/maker-checker.
3. Batches A–D in priority order: configuration/forms/workflow; registration to licence issuance; post-licence, renewals and variations; returns and prudential; risk and planning; examinations and findings; complaints, enforcement and appeals; correspondence, documents and reporting.
4. Complete at least one more end-to-end business journey as QA personas in the browser.

## Rules
- Use real browser actions only. APIs are for read-only checks and negative authorization tests.
- Fix narrow frontend defects immediately and retest them.
- Record backend or database needs for approval and move on.
- No real emails, no publishing, and no changes to business records.
- D2, SEC-01 A/B/C and AML-CLOSE-08 stay unchanged.
- Update only `.lovable/reviews/functional-tracker.md`, with counts against 123 features, 369 cases and 26 journeys.
