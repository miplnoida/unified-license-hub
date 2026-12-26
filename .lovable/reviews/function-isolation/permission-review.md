# Restricted licensing packages — owner approval required

These are proposed new custom internal roles, not changes to standard roles and not grants to real employees. Do not mark either role as administrator or use system-role equivalence to evade an exact-role stage. Permissions from existing roles remain additive; a restricted role does not remove unrelated rights already held.

## Licensing Officer — Licensing Operations
For Aarti’s authorised Officer Review. Proposed exact permissions:
- application_management.view — read the authorised application and supporting files.
- application_management.review — review work.
- application_management.edit — permitted officer edits only; no applicant impersonation.
- application_management.workflow_action — required by the normal workflow-action handler.
- application_management.approve — officer-stage progression only; the configured final stage still blocks final approval.
- licensing.view — licensing workspace read access.
- license_management.view — the linked licence record.
- workflow_management.view — view the unchanged workflow.

Compared with standard Licensing Officer: retain application_management.approve/edit/view, license_management.view, licensing.view and workflow_management.view. Add application_management.review/workflow_action explicitly. Exclude every other standard permission listed below:
```text
application_management.create
application_management.reject
complaint_management.create
complaint_management.edit
complaint_management.upload_documents
complaint_management.view
license_appeals.assign_panel
license_appeals.create
license_appeals.decide
license_appeals.edit
license_appeals.manage_config
license_appeals.view
license_management.approve
license_management.create
license_management.edit
license_management.manage_license_actions
licensing.add_legal_notes
licensing.approve
licensing.conditional_approve
licensing.flag_concern
licensing.override_ai_recommendation
licensing.recommend_conditions
licensing.reject
licensing.respond_rfi
licensing.sign_enforcement_order
licensing.upload_documents
prudential_supervision.conduct_onsite_examination
prudential_supervision.create
prudential_supervision.delete
prudential_supervision.edit
prudential_supervision.initiate_supervisory_action
prudential_supervision.manage_config
prudential_supervision.manage_remediation
prudential_supervision.record_camels_assessment
prudential_supervision.review_returns
prudential_supervision.run_analytics
prudential_supervision.set_ewi_rules
prudential_supervision.view
prudential_supervision.view_all_entities
prudential_supervision.workflow_action
registration_management.approve
registration_management.create
registration_management.edit
registration_management.reject
registration_management.view
report_management.export
report_management.view
```

## Approver — Licensing Decisions
For Anisha’s authorised licensing decisions. Proposed exact permissions:
- application_management.view
- application_management.workflow_action
- application_management.approve
- application_management.reject
- license_management.view
- license_management.approve
- licensing.view
- licensing.approve
- licensing.reject
- licensing.conditional_approve
- licensing.issue_digital_license
- workflow_management.view

Read permissions support the application, linked licence and workflow. Decision/issuance permissions support the final licensing result; unchanged stage, scope, readiness and independent-approval checks still apply. Compared with canonical Approver/Decision-Maker, add application_management.workflow_action and workflow_management.view explicitly; exclude:
```text
complaint_management.edit
complaint_management.view
license_appeals.assign_panel
license_appeals.create
license_appeals.decide
license_appeals.edit
license_appeals.manage_config
license_appeals.view
license_appeals.view_all_entities
licensing.override_ai_recommendation
licensing.sign_enforcement_order
registration_management.approve
registration_management.reject
registration_management.view
report_management.view
returns_management.approve
returns_management.view
```

## Scope and compatibility
Use existing enforceable regulator/sector responsibility rules for the approved Saint Lucia/Apex/International Bank scope; do not add all-entity or administrator privileges. Supporting files inherit the authorised application/source record; neither proposal grants general document, finance, complaint, returns, supervision, enforcement or report powers.

The live Real Estate Licence Approval Workflow has exactly two stages: Licensing Officer Review and Final Approval. Each names the exact existing standard role ID and does not enable equivalence. These new role IDs cannot satisfy those unchanged steps. Other workflow stages must be checked separately; no third officer is inferred for this two-stage workflow.

Under the instruction not to change workflows, the recommendation remains HOLD. An owner decision is required before any eligibility-list-only configuration adjustment; stage order, actions, readiness and independent approvals must remain unchanged. Approving these permission proposals alone does not approve that adjustment or any real-employee grant. End-to-end success with the proposals remains blocked until eligibility is resolved.
