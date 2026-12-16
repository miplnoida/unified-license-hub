# Applicant application view

Rule: pre/post applicants must not see the Current Step tab; Preview at the bottom of Details only displays saved answers.

## Code-read coverage
- Applications list: pre/post rows and View actions share `/applications/:id`; both reach the changed detail screen.
- Dashboard route: both audiences use the same ApplicationDetail route. No separate post-licence detail screen exists in this route registry.
- ApplicationDetail: Current Step trigger, summary and WorkflowPanel require internal audience. External direct `tab=workflow` falls back to Details. Other manual workflow cards already require internal audience.
- CaseSnapshotFields: Current Step field is inside the internal-only Details block.
- ApplicationCaseHeader: displays case summary, not a Current Step tab or navigation action; unchanged.
- SubmittedForms: uses saved answers and pinned versions, read-only unless existing server-authorized edit journey permits changes; unchanged.
- ApplicationReviewBuilder and ReviewAcknowledgement: preview-only skips declaration, consent and forward button; ordinary Review & Submit remains unchanged.
- Background jobs/database commands: no new calls or writes for preview; existing workflow resolution and submitted-answer read functions are unchanged. No database functions were modified or claimed live-verified.
- Other Current Step surfaces found in registration review, F&P, returns, licences and conduct concern separate workflows, not the application tab requested here; unchanged.

## Verification
- 48 tests passed across applicationViewMode, applicationReviewAnswers, applicationActionPolicy and applicantApplicationActions.
- Browser: actual application detail page with fully intercepted service responses and simulated pre_licensee / licensee_primary accounts; external workflow link shows Details, tab absent, Preview shows stored fixture answer, no declaration or forward button, Close preview succeeds.
- Screenshots reviewed for both audiences. Browser script: `/tmp/browser/application-detail-preview/check.py`.
- No genuine account used, records changed, email dispatched or publication performed. Signed-in live-account journey remains unverified.