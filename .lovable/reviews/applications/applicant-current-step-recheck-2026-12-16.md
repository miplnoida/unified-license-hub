# Applicant Current Step follow-up

## Rule
Pre- and post-licence applicants must not see the staff Current Step workspace or its Details summary. Their bottom Details Preview remains read-only; staff retain their workspace.

## Reproduction and correction
The screenshot shows both the Current Step tab and Details summary, as well as Fees, Decision and Consolidated Case: all follow the same Application Detail `isInternal` decision. That decision incorrectly treated `application_management.view` as a staff audience signal.

A Chromium check on the actual page reproduced the problem with an authenticated external context carrying application-view permission. Direct `?tab=workflow` selected Current Step and rendered the staff tabs. The previous simulated check lacked `authenticated: true`, causing the canonical response to be discarded and therefore missing this branch.

Application Detail now takes the resolved internal audience from `useUserDynamicPermissions`, and waits for audience loading. Permissions, role assignments, stored data and server functions are unchanged.

## Code-read inventory
- Application Detail is the shared `/applications/:id` screen for pre/post applications. Current Step tab, direct workflow links, Details CaseSnapshotFields, ApplicationCurrentStepSummary, WorkflowPanel, manual review and edit-request panels all follow its corrected audience. Preview and external case-model reads now follow the external branch.
- CaseSnapshotFields is called only by Application Detail, within the internal guard. ApplicationCurrentStepSummary likewise has only this guarded caller.
- ApplicationCaseHeader receives the corrected audience; useApplicationCase keys and sends that audience to the server.
- Stored `application_case` SQL has an external branch and omits the appended internal fields. Read only; runtime database state not queried and no server change made.
- RegistrationReviewDetail is the other WorkflowPanel caller, under the separate administration registration-management route. It is not the applicant application screen; unchanged.
- PostLicenseApplicationForms is a separate applicant entry/review journey, not a Current Step tab; no matching staff tab found. Its wizard state remains unchanged.
- StatusTimeline shows general application progress, not the staff Current Step workspace; unchanged.
- Other domains' current-step workspaces are unrelated to this applicant Application View request and were not modified. No background job is involved in rendering these application tabs.

## Checks
- `bun run test -- src/test/applicationDetailAudience.test.tsx src/test/applicationViewMode.test.ts src/test/applicationReviewAnswers.test.tsx --maxWorkers=2`: 22 passed.
- `/tmp/browser/application-audience-recheck/check.py`: pre-licensee and Primary User with authenticated external application-view permission, at the reported application address using intercepted synthetic responses: Current Step tab and Details field absent; direct workflow link falls back to Details; bottom Preview opens saved answers without checkbox or forward action and closes. Staff retains the tab and summary. Screenshots inspected.
- Browser runs showed network/teardown console errors; no claim of an error-free full application journey. The visibility and Preview assertions passed.
- Preview build entry after the source edit: build OK. No live signed-in applicant verification, writes, real email, payment, publication or certification status changes.