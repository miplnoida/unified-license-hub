# Approval Workflows regulator banner

## Rule
Authorised users can read workflows without a remembered working regulator deciding page access. New workflows explicitly name their owning regulator; server permission checks remain the authority.

## Checked paths
- `WorkflowList.tsx`: list and optional filter already independent of remembered regulator; removed banner. Lookup errors no longer turn a successful workflow read into a list error.
- New Workflow header and empty-list entry: both reset explicit regulator choice; missing or unmanageable choice cannot reach a save.
- Blank and legacy-template creation: duplicate check and atomic workflow/steps command use the selected owner.
- V2-template creation: workflow insert uses selected owner; snapshot application targets the returned workflow ID, not global regulator context.
- Existing workflow editing: retains `editTarget.regulator_id`; unchanged.
- `useWorkflowEngine.ts`: list, direct creation and atomic creation hooks forward the supplied regulator; unchanged.
- `workflowTemplateSnapshot.ts`: snapshot application binds steps to workflow ID; unchanged. No background job is invoked by the removed banner.
- `RegulatorContext.tsx`, `workingRegulator.ts`, `WorkingRegulatorBar.tsx`: reviewed option derivation and warning behaviour; unchanged. The screenshot's empty options in the genuine Super Admin session are not diagnosed by these frontend tests.
- Historical migrations for `can_read_approval_config`, `can_mutate_approval_config` and `create_approval_workflow_with_steps`: read, not changed; live database definitions and permission state not independently queried.

## Other shared-banner consumers: read, unchanged by approved scope
These still display Working Regulator and depend on its selection for taxonomy, list filtering or save ownership. They do not follow the proposed no-banner presentation rule if extended beyond Approval Workflows; removal needs a separate scoped review rather than hiding their owner selection.
- License Expiry & Renewal: taxonomy lookup selection.
- Return Configurations: sector/sub-sector choices.
- Late Fees Configuration: sector choices.
- Due Date Management: sector choices.
- Cutoff Configuration: sector choices.
- Legacy Return Configuration: list filtering and save owner.
- Pre-License Forms and Post-License Forms: template list filtering.
- Form Management: template list filtering.
- Form Builder: taxonomy and fallback ownership.
- Master Configuration: lists, import ownership and creation default.
- License Action Forms: duplicate matching and save owner.
- Fee Management: lists, taxonomy, duplicate checks and save owner.

## Verification
- 39 tests passed across workflow creation scope, workflow list scope, workflow-page permission/creation tests, regulator scope contract and managed-regulator rules.
- Page tests exercised blank, legacy-template and V2-template creation with explicit regulator `r2` while the mocked browser context remembered `r1`; no real records created.
- Preview build: OK. Existing test warnings include SweetAlert stylesheet parsing in jsdom and unrelated nesting warnings; tests were not weakened.
- Desktop/mobile browser attempts reached `/login?redirect=%2Fworkflows` with no page errors. Authenticated path: UNVERIFIED; no approved existing synthetic QA session available. These attempts do not prove the signed-in page or real creation flow.
- No backend, role, permission, existing workflow, payment or notification records changed; nothing published.