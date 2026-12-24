# T06-06 suspension and reinstatement, 24 Dec 2026 (LIC-2026-000168, QA-E3 Registration Applicant Limited)
Officer: licensing_officer; decision: licensing_supervisor; company: qa-e3-primary (temporary password reset, shared one restored, no email).
- A PASS: LM-2026-000170 notice, response with QA-response.pdf, review, suspension decided for 2026-12-29 (LD-2026-000036; licence stayed Active). LM-2026-000171 brought it forward to 2026-12-24 (LD-2026-000037, Suspended). LM-2026-000172 reinstated (LD-2026-000038, Active, no planned suspension left).
- B PASS: 20+ refusals before notice, without response, wrong stage, missing fields, past/today deadline, future received/reinstatement date, foreign document, read-only officer, company, other company, direct status/history edits. "Self-decision" is accepted by owner decision of 21 Dec, so not a refusal.
- C PASS: history, planned date, decisions, audit entries and register agree after reload and new sign-in; suspended company could not start a request (server refusal) or a return; both open again after reinstatement; review notes and response file not readable by the company. Public register hides the licence while suspended (owner decision).
## Fixed
- perform-license-action set a status without notice or response: closed (every call refused and logged).
- 0327 dates, response document, executor closed to signed-in users; 0328 company sees outcomes only, officer must have access to the licence; 0329 history written by commands only.
- Licence page refreshes status, banner and history after a step; refusals shown in words.
## Limits
- A suspension decided for a later date cannot be cancelled before that date; Reinstate appears only once the licence is suspended.
- Legal basis text and response wording were invented for the test.
- One undone rehearsal of APP-2026-002073 confirms final approval of renewals still works.
## Undo
Run the four *.before.sql files; recreate policies from drizzle/migrations history; restore the function from git.
## Independent review
One high finding (officers could update a licence's status directly through the leftover `licenses_update` rule): not reproducible. Update/insert/delete on `licenses` was withdrawn from signed-in users in 20260821134636; the live grants confirm it and the officer's and company's direct edits were refused (403). No change made.
Open point: a custom role holding only licence permissions cannot open a response document; standard licensing roles can.
