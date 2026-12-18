# Internal application Current Step

## Rule
Internal admin/staff users must be able to find Current Step and their existing authorised review actions. Applicants, pre-licensees and post-licensees must never receive staff review controls. Visibility does not grant action authority.

## Locations checked by reading code
- Application Details: violated discoverability by labelling the tab Review and hiding it when action panels were unavailable. Fixed to Current Step for resolved internal users, with an unavailable/loading explanation.
- Application Details direct workflow links: could redirect while canonical audience was loading. Fixed to wait for both portal and audience resolution.
- Shared WorkflowPanel, consumed by Application Details and Registration Review Detail: inferred internal status from module access. Fixed to use canonical internal audience and show unresolved access as loading. Per-step action checks and server commands remain unchanged.
- Applications List, Application Queue and dashboard route registry: use the common application detail page; no separate Current Step implementation to change.
- ApplicationCaseHeader and ApplicationCurrentStepSummary: display case-model data, not action authority; header does not render a separate Current Step control, summary is not currently mounted by Application Details. Left unchanged.
- Manual review, pending edit-request and correction panels: remain in the existing workflow workspace, with existing eligibility unchanged.
- Workflow action engine and application/registration action functions: preserve authenticated module permission gates and server transition authority. No changes.
- Database application_workflow_view and user_can_act_on_workflow_step: workflow resolution and configured actor/action checks remain authoritative. No changes.
- SLA escalation sweep: worker-authenticated processing of active SLA records, not a user-tab visibility path. No changes or execution.
- Other modules' Current Step surfaces (licences, returns, examinations and conduct) are separate lifecycle controllers, not application tabs; no changes under this application-scoped request.

## Record check
Read-only query: APP-2026-002051 is in_progress with submitted_at, workflow_id and current_step_id all null. This record is not awaiting staff approval; no status eligibility was broadened and no workflow started.

## Verification
- 81 tests passed across six focused files: audience, view mode, deep-link loading, unavailable/closed messages, shared application/registration workflow panel, submission navigation and action filtering.
- Latest build entry passed.
- Actual requester's applicant session: Applications → View has no Current Step; direct ?tab=workflow returns to Details.
- Isolated browser internal-audience response, with workflow resolver stubbed off: existing closed application shows Current Step, preserves direct link and presents closed-state explanation. No writes or decisions executed.
- Shared panel render tests cover both application and registration, external users with module access, internal users with applicant legacy projection, and loading.

## Unverified
Full genuine admin/assigned-officer approval, live manual-review and correction actions, and live registration approval were not exercised. The available session is external; browser internal evidence uses mocked audience responses, not a real staff sign-in. Code is not published to the custom domain; separate approval is required.

## Manual paths
- Admin/staff → Applications or Application Queue → open submitted application → Current Step → existing permitted action.
- Applicant/pre-licensee/post-licensee → Applications → View: no Current Step. Direct detail ?tab=workflow returns to Details.
- Admin/staff → open unsubmitted or closed application → Current Step: explanation rather than an invented action.
- Admin → Registration Review → open registration → Approval Workflow: existing shared review remains staff-only.