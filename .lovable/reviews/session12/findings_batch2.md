# Batch 2 certification — static, read-only review

## Scope and evidence limits
Reviewed every open ID in session12/open_01.md and open_19.md against current source, Supabase baseline/migrations and Drizzle migrations. Project and database unchanged; no edge invocation, email, load test, full suite, or AML/CFT assessment code changes. No runtime mutation or live SQL performed. Status is code-review disposition, not an executed QA pass. Earlier tracker consulted; prior observations are not automatically current defects. Line references refer to repository source; SQL applicability must be verified against deployed migration ledger before deployment.

A confirmed defect anywhere in a case journey makes that case DEFECT; this does not assert every other part passed. BLOCKED is reserved for named owner-provided acceptance artifacts or operational access. Repeated defects intentionally link several test IDs. READY_FOR_QA is not used where the requested breadth was not established end to end.

## Counts

READY_FOR_QA: 0, DEFECT: 19, BLOCKED: 12. Total: 31 cases; 10 unique confirmed defects.

## T01-01-B — DEFECT

Route /admin/masters/sectors, /sub-sectors, /categories, /services → MasterConfiguration → useMasterMutations/configSave/configRetire → config_save/config_retire. UI and registry require settings.edit; authenticated direct DML is governed/revoked, SECURITY DEFINER writer rechecks config_can_write and appends config_change_log. Readback: sectors/sub_sectors/categories/services(id,name,status,sector_id,sub_sector_id), regulators(id,name,status), config_change_log(table_name,record_id,action,old_data,new_data,changed_by,changed_at).
Confirmed **D2-01**: invalid cross-parent IDs/blank names are not rejected by these server rules. Retest UI Add → Name, parent selections, Status → Create; Edit → Update; Delete/retire → confirm. Regulator uses same governed registry permission.

## T01-02-A — BLOCKED

Traced configuration /admin/masters/services → useMasterMutations → governed settings.edit writer and exact scoped-name uniqueness; consumer /post-license/new → NewPostLicenseApplication.tsx:49-104 → useLicenseEntitlements/entity_license_entitlements plus post_license_service_form_set. Consumer filters active services by licence subsector/sector. Licence type in NewApplication.tsx:1150 is a derived taxonomy label, not a separately editable licence-type register. **Owner required:** approved F01-02 licence-type/sector/category/service eligibility matrix and confirmation whether “licence type” means taxonomy combination or a distinct master. Without this specification, cannot call the implementation wrong or certify only eligible services. Readback: services(id,sector_id,sub_sector_id,status), licences/entitlement resolver output, applications(license_type,sector_id,sub_sector_id,category_id,service_id). No missing distinct table is asserted as a defect.

## T01-02-B — BLOCKED

Traced configuration /admin/masters/services → useMasterMutations → governed settings.edit writer and exact scoped-name uniqueness; consumer /post-license/new → NewPostLicenseApplication.tsx:49-104 → useLicenseEntitlements/entity_license_entitlements plus post_license_service_form_set. Consumer filters active services by licence subsector/sector. Licence type in NewApplication.tsx:1150 is a derived taxonomy label, not a separately editable licence-type register. **Owner required:** approved F01-02 licence-type/sector/category/service eligibility matrix and confirmation whether “licence type” means taxonomy combination or a distinct master. Without this specification, cannot call the implementation wrong or certify only eligible services. Readback: services(id,sector_id,sub_sector_id,status), licences/entitlement resolver output, applications(license_type,sector_id,sub_sector_id,category_id,service_id). No missing distinct table is asserted as a defect.

## T01-02-C — BLOCKED

Traced configuration /admin/masters/services → useMasterMutations → governed settings.edit writer and exact scoped-name uniqueness; consumer /post-license/new → NewPostLicenseApplication.tsx:49-104 → useLicenseEntitlements/entity_license_entitlements plus post_license_service_form_set. Consumer filters active services by licence subsector/sector. Licence type in NewApplication.tsx:1150 is a derived taxonomy label, not a separately editable licence-type register. **Owner required:** approved F01-02 licence-type/sector/category/service eligibility matrix and confirmation whether “licence type” means taxonomy combination or a distinct master. Without this specification, cannot call the implementation wrong or certify only eligible services. Readback: services(id,sector_id,sub_sector_id,status), licences/entitlement resolver output, applications(license_type,sector_id,sub_sector_id,category_id,service_id). No missing distinct table is asserted as a defect.

## T01-03-B — DEFECT

Route /admin/forms/create (admin/developer/super_admin audience plus form_management permissions) → FormBuilder handleSave / handleMultiSheetImport → useFormTemplates → form_templates/form_versions/form_fields/field_conditions and direct workbook inserts. Form types include text, number, decimal, email, phone, date, textarea, select, multi_select, checkbox, radio, file, paragraph, heading, table, calculated (src/types/formBuilder.ts:67). Historical versions branch drafts (useFormTemplates.ts:750-820); publishing is separate from Save. **D2-02** confirms failed workbook/dependency validation can leave partial records or claim success. QA: choose Returns + Sector/Sub-Sector/Category, import multi-sheet workbook with cross-sheet rule; inspect return_templates, form_templates(return_template_id,status), form_versions(template_id,version,schema_snapshot,status), form_field_dependencies. Negative type/conditional-rule server coverage beyond this confirmed failure remains SUSPECT; no claim that every field is validated server-side.

## T01-04-A — DEFECT

Route /admin/rule-engine → New/Edit rule → conditions/actions, effective dates → Save draft → sandbox test → Activate. RuleEditor → engine_rule_save / engine_rule_activate / engine_rule_deactivate; activation requires can_activate_rule_engine and passed test. SECURITY DEFINER activation writes engine_rules, engine_rule_versions and ADMIN_RULE_ACTIVATED audit, but no independent approval: **D2-03**. Readback engine_rules(id,version,active_version,status,effective_from,effective_to,activated_by), engine_rule_tests(rule_id,version,passed), engine_rule_versions(rule_id,version,snapshot). Runtime effective-date selection exists (20260804044435…sql:78-79); not equivalent to approved-version governance. This finding applies to the shared rule-engine policy path; owner should identify any different intended F01-04 policy subsystem before retest.

## T01-04-B — DEFECT

Route /admin/rule-engine → New/Edit rule → conditions/actions, effective dates → Save draft → sandbox test → Activate. RuleEditor → engine_rule_save / engine_rule_activate / engine_rule_deactivate; activation requires can_activate_rule_engine and passed test. SECURITY DEFINER activation writes engine_rules, engine_rule_versions and ADMIN_RULE_ACTIVATED audit, but no independent approval: **D2-03**. Readback engine_rules(id,version,active_version,status,effective_from,effective_to,activated_by), engine_rule_tests(rule_id,version,passed), engine_rule_versions(rule_id,version,snapshot). Runtime effective-date selection exists (20260804044435…sql:78-79); not equivalent to approved-version governance. This finding applies to the shared rule-engine policy path; owner should identify any different intended F01-04 policy subsystem before retest.

## T01-04-C — DEFECT

Route /admin/rule-engine → New/Edit rule → conditions/actions, effective dates → Save draft → sandbox test → Activate. RuleEditor → engine_rule_save / engine_rule_activate / engine_rule_deactivate; activation requires can_activate_rule_engine and passed test. SECURITY DEFINER activation writes engine_rules, engine_rule_versions and ADMIN_RULE_ACTIVATED audit, but no independent approval: **D2-03**. Readback engine_rules(id,version,active_version,status,effective_from,effective_to,activated_by), engine_rule_tests(rule_id,version,passed), engine_rule_versions(rule_id,version,snapshot). Runtime effective-date selection exists (20260804044435…sql:78-79); not equivalent to approved-version governance. This finding applies to the shared rule-engine policy path; owner should identify any different intended F01-04 policy subsystem before retest.

## T01-05-A — DEFECT

Live route /workflows (not the unused static WorkflowConfig component) → WorkflowList → useWorkflowEngine create-with-steps, approval_step_save/delete, reorder_approval_steps → usePublishWorkflowVersion → publish_workflow_version. UI checks workflow_management create/edit/manage_config/publish; step writer assert_workflow_config_writer rechecks edit/manage_config/publish. Publish checks workflow_management.publish, but **D2-04** permits invalid snapshots through direct RPC. QA controls: New workflow, name/type/taxonomy, add/edit steps and Approver configuration, action routing/notifications, Publish version. Readback approval_workflows(current_published_version_id), approval_steps, approval_workflow_versions(version_number,snapshot,status), workflow_instances(workflow_version_id,version_snapshot). Version pinning exists; invalid publish must be closed before certifying runtime paths.

## T01-05-B — DEFECT

Live route /workflows (not the unused static WorkflowConfig component) → WorkflowList → useWorkflowEngine create-with-steps, approval_step_save/delete, reorder_approval_steps → usePublishWorkflowVersion → publish_workflow_version. UI checks workflow_management create/edit/manage_config/publish; step writer assert_workflow_config_writer rechecks edit/manage_config/publish. Publish checks workflow_management.publish, but **D2-04** permits invalid snapshots through direct RPC. QA controls: New workflow, name/type/taxonomy, add/edit steps and Approver configuration, action routing/notifications, Publish version. Readback approval_workflows(current_published_version_id), approval_steps, approval_workflow_versions(version_number,snapshot,status), workflow_instances(workflow_version_id,version_snapshot). Version pinning exists; invalid publish must be closed before certifying runtime paths.

## T01-05-C — DEFECT

Live route /workflows (not the unused static WorkflowConfig component) → WorkflowList → useWorkflowEngine create-with-steps, approval_step_save/delete, reorder_approval_steps → usePublishWorkflowVersion → publish_workflow_version. UI checks workflow_management create/edit/manage_config/publish; step writer assert_workflow_config_writer rechecks edit/manage_config/publish. Publish checks workflow_management.publish, but **D2-04** permits invalid snapshots through direct RPC. QA controls: New workflow, name/type/taxonomy, add/edit steps and Approver configuration, action routing/notifications, Publish version. Readback approval_workflows(current_published_version_id), approval_steps, approval_workflow_versions(version_number,snapshot,status), workflow_instances(workflow_version_id,version_snapshot). Version pinning exists; invalid publish must be closed before certifying runtime paths.

## T01-06-A — DEFECT

Routes /admin/fees → FeeManagement/configSave fee_configurations/fee_rules/fee_types; /settings/currency → currency_master_save, monetary_config_save, fx_rate_propose/decide/supersede; /admin/sla-manager → SlaManager/configSave business_calendar_profiles/holidays and calendar process assignments. Registry fee permissions and workflow_management create/manage_config are enforced by governed writers; monetary RPCs are separate. However /settings/schedule exposes Save Changes/Add Holiday/delete controls without handlers: **D2-05**, so the advertised calendar journey cannot persist. QA after fix: use Business Calendars, create/edit profile, add holiday, assign process, save; read business_calendar_profiles, business_calendar_holidays(profile_id,holiday_date), business_calendar_process_assignments, fee_configurations, fee_rules, currencies, fx_rates(effective_from,effective_to,status), config_change_log. Full cross-currency calculation accuracy requires approved fee/rounding examples; not certified here.

## T01-06-B — DEFECT

Routes /admin/fees → FeeManagement/configSave fee_configurations/fee_rules/fee_types; /settings/currency → currency_master_save, monetary_config_save, fx_rate_propose/decide/supersede; /admin/sla-manager → SlaManager/configSave business_calendar_profiles/holidays and calendar process assignments. Registry fee permissions and workflow_management create/manage_config are enforced by governed writers; monetary RPCs are separate. However /settings/schedule exposes Save Changes/Add Holiday/delete controls without handlers: **D2-05**, so the advertised calendar journey cannot persist. QA after fix: use Business Calendars, create/edit profile, add holiday, assign process, save; read business_calendar_profiles, business_calendar_holidays(profile_id,holiday_date), business_calendar_process_assignments, fee_configurations, fee_rules, currencies, fx_rates(effective_from,effective_to,status), config_change_log. Full cross-currency calculation accuracy requires approved fee/rounding examples; not certified here.

## T01-06-C — DEFECT

Routes /admin/fees → FeeManagement/configSave fee_configurations/fee_rules/fee_types; /settings/currency → currency_master_save, monetary_config_save, fx_rate_propose/decide/supersede; /admin/sla-manager → SlaManager/configSave business_calendar_profiles/holidays and calendar process assignments. Registry fee permissions and workflow_management create/manage_config are enforced by governed writers; monetary RPCs are separate. However /settings/schedule exposes Save Changes/Add Holiday/delete controls without handlers: **D2-05**, so the advertised calendar journey cannot persist. QA after fix: use Business Calendars, create/edit profile, add holiday, assign process, save; read business_calendar_profiles, business_calendar_holidays(profile_id,holiday_date), business_calendar_process_assignments, fee_configurations, fee_rules, currencies, fx_rates(effective_from,effective_to,status), config_change_log. Full cross-currency calculation accuracy requires approved fee/rounding examples; not certified here.

## T19-01-A — DEFECT

Route /my-work → MyWork/useSupervisoryWorkQueue → supervisory_work_queue canonical read model; assignment hook → supervisory_work_item_assign → supervisory_work_assignment and compliance audit. **D2-07**: queue offers filters/links but no Claim/Delegate/Reassign. **D2-06**: authenticated assignment RPC accepts arbitrary recognized-prefix UUID and broad permission union without source visibility/state validation. Readback supervisory_work_assignment(work_key,source_id,assigned_to,assigned_team,assigned_by,assigned_at,note), queue effective_owner_id/effective_team_id/due fields and compliance audit. Earlier DEF-E3-68 and DEF-E3-69 are NOT reasserted: counts/source closure need scoped live fixtures. No AML assessment implementation inspected or changed.

## T19-01-B — DEFECT

Route /my-work → MyWork/useSupervisoryWorkQueue → supervisory_work_queue canonical read model; assignment hook → supervisory_work_item_assign → supervisory_work_assignment and compliance audit. **D2-07**: queue offers filters/links but no Claim/Delegate/Reassign. **D2-06**: authenticated assignment RPC accepts arbitrary recognized-prefix UUID and broad permission union without source visibility/state validation. Readback supervisory_work_assignment(work_key,source_id,assigned_to,assigned_team,assigned_by,assigned_at,note), queue effective_owner_id/effective_team_id/due fields and compliance audit. Earlier DEF-E3-68 and DEF-E3-69 are NOT reasserted: counts/source closure need scoped live fixtures. No AML assessment implementation inspected or changed.

## T19-01-C — DEFECT

Route /my-work → MyWork/useSupervisoryWorkQueue → supervisory_work_queue canonical read model; assignment hook → supervisory_work_item_assign → supervisory_work_assignment and compliance audit. **D2-07**: queue offers filters/links but no Claim/Delegate/Reassign. **D2-06**: authenticated assignment RPC accepts arbitrary recognized-prefix UUID and broad permission union without source visibility/state validation. Readback supervisory_work_assignment(work_key,source_id,assigned_to,assigned_team,assigned_by,assigned_at,note), queue effective_owner_id/effective_team_id/due fields and compliance audit. Earlier DEF-E3-68 and DEF-E3-69 are NOT reasserted: counts/source closure need scoped live fixtures. No AML assessment implementation inspected or changed.

## T19-03-A — DEFECT

Route /settings/package → SubscriptionPackageSettings → system_subscription_package_set → singleton/history. Super-admin requirement matches server; authenticated SELECT RLS, history super-admin-only (drizzle/0003). Fields Package, module overrides, Reason (>=5 chars), Apply package → Apply confirmation. Client hook fails closed on unreadable package. **D2-08**: server business mutation/worker entry points do not derive authorization from disabled package. Readback system_subscription_package(active_package,module_overrides,updated_by,updated_at), system_subscription_package_history(previous_package,new_package,reason,changed_by); disabling then using a retained governed module permission bypasses visibility restriction.

## T19-03-C — DEFECT

Route /settings/package → SubscriptionPackageSettings → system_subscription_package_set → singleton/history. Super-admin requirement matches server; authenticated SELECT RLS, history super-admin-only (drizzle/0003). Fields Package, module overrides, Reason (>=5 chars), Apply package → Apply confirmation. Client hook fails closed on unreadable package. **D2-08**: server business mutation/worker entry points do not derive authorization from disabled package. Readback system_subscription_package(active_package,module_overrides,updated_by,updated_at), system_subscription_package_history(previous_package,new_package,reason,changed_by); disabling then using a retained governed module permission bypasses visibility restriction.

## T19-05-A — DEFECT

Route /settings/integrations → Retry Queue / Dead Letter → Retry now/Retry, enter justification, confirm; panel calls integration_retry_now/cancel and integration_dlq_retry/resolve. Operator assertion requires settings.edit; server locks row, preserves fingerprint and logs compliance audit. Scheduled worker claims leases and invokes canonical integration service; redacted payloads are explicitly blocked. **D2-09**: Run worker now user-JWT call is refused by worker guard. **D2-10**: retry-now lacks wrong-state check. Readback integration_retry_queue(status,attempts,next_attempt_at,lease_owner,leased_until,idempotency_fingerprint,attempt_history,last_integration_log_id), integration_dead_letter(resolution_status,last_retried_at), integration logs and compliance audit. Provider-side idempotency still requires a provider sandbox fixture; do not send real requests during review.

## T19-05-B — DEFECT

Route /settings/integrations → Retry Queue / Dead Letter → Retry now/Retry, enter justification, confirm; panel calls integration_retry_now/cancel and integration_dlq_retry/resolve. Operator assertion requires settings.edit; server locks row, preserves fingerprint and logs compliance audit. Scheduled worker claims leases and invokes canonical integration service; redacted payloads are explicitly blocked. **D2-09**: Run worker now user-JWT call is refused by worker guard. **D2-10**: retry-now lacks wrong-state check. Readback integration_retry_queue(status,attempts,next_attempt_at,lease_owner,leased_until,idempotency_fingerprint,attempt_history,last_integration_log_id), integration_dead_letter(resolution_status,last_retried_at), integration logs and compliance audit. Provider-side idempotency still requires a provider sandbox fixture; do not send real requests during review.

## T19-05-C — DEFECT

Route /settings/integrations → Retry Queue / Dead Letter → Retry now/Retry, enter justification, confirm; panel calls integration_retry_now/cancel and integration_dlq_retry/resolve. Operator assertion requires settings.edit; server locks row, preserves fingerprint and logs compliance audit. Scheduled worker claims leases and invokes canonical integration service; redacted payloads are explicitly blocked. **D2-09**: Run worker now user-JWT call is refused by worker guard. **D2-10**: retry-now lacks wrong-state check. Readback integration_retry_queue(status,attempts,next_attempt_at,lease_owner,leased_until,idempotency_fingerprint,attempt_history,last_integration_log_id), integration_dead_letter(resolution_status,last_retried_at), integration logs and compliance audit. Provider-side idempotency still requires a provider sandbox fixture; do not send real requests during review.

## T19-06-A — BLOCKED

Screen /settings/data is not a restore drill: backup frequency/retention/Auto Backup are uncontrolled defaults; Export buttons call authorizedExport, not a database restore. No restore was attempted. Database grants/RLS cannot demonstrate infrastructure RPO/RTO. **Owner required:** approved RPO and RTO values, authorized isolated restore target and credentials, backup/PITR artifact plus timestamp, restore runbook/operator, and reconciled seed case IDs. Execute owner-run restore, record start/end and recovered transaction timestamp, then read canonical cases and permissions in restored target. Do not treat application export as proof of backup recovery.

## T19-06-B — BLOCKED

Screen /settings/data is not a restore drill: backup frequency/retention/Auto Backup are uncontrolled defaults; Export buttons call authorizedExport, not a database restore. No restore was attempted. Database grants/RLS cannot demonstrate infrastructure RPO/RTO. **Owner required:** approved RPO and RTO values, authorized isolated restore target and credentials, backup/PITR artifact plus timestamp, restore runbook/operator, and reconciled seed case IDs. Execute owner-run restore, record start/end and recovered transaction timestamp, then read canonical cases and permissions in restored target. Do not treat application export as proof of backup recovery.

## T19-06-C — BLOCKED

Screen /settings/data is not a restore drill: backup frequency/retention/Auto Backup are uncontrolled defaults; Export buttons call authorizedExport, not a database restore. No restore was attempted. Database grants/RLS cannot demonstrate infrastructure RPO/RTO. **Owner required:** approved RPO and RTO values, authorized isolated restore target and credentials, backup/PITR artifact plus timestamp, restore runbook/operator, and reconciled seed case IDs. Execute owner-run restore, record start/end and recovered transaction timestamp, then read canonical cases and permissions in restored target. Do not treat application export as proof of backup recovery.

## T19-07-A — BLOCKED

No single screen/hook/RPC can establish the agreed platform performance/accessibility result; tests span routes and their RLS-protected queries. Static review cannot demonstrate throughput, browser behavior or keyboard operation. **Owner required:** approved concurrent-user/throughput and p95/p99/error targets, representative dataset, authorized isolated load environment, agreed browser/assistive-technology matrix and accessibility acceptance standard. No load or full suite run; production endpoints were not exercised. Capture per-route browser/keyboard evidence plus server timing; no unsupported performance pass is claimed.

## T19-07-B — BLOCKED

No single screen/hook/RPC can establish the agreed platform performance/accessibility result; tests span routes and their RLS-protected queries. Static review cannot demonstrate throughput, browser behavior or keyboard operation. **Owner required:** approved concurrent-user/throughput and p95/p99/error targets, representative dataset, authorized isolated load environment, agreed browser/assistive-technology matrix and accessibility acceptance standard. No load or full suite run; production endpoints were not exercised. Capture per-route browser/keyboard evidence plus server timing; no unsupported performance pass is claimed.

## T19-07-C — BLOCKED

No single screen/hook/RPC can establish the agreed platform performance/accessibility result; tests span routes and their RLS-protected queries. Static review cannot demonstrate throughput, browser behavior or keyboard operation. **Owner required:** approved concurrent-user/throughput and p95/p99/error targets, representative dataset, authorized isolated load environment, agreed browser/assistive-technology matrix and accessibility acceptance standard. No load or full suite run; production endpoints were not exercised. Capture per-route browser/keyboard evidence plus server timing; no unsupported performance pass is claimed.

## T19-08-A — BLOCKED

Repository has supabase/baseline, Supabase migrations and drizzle/migrations; schema code alone does not establish migration population reconciliation, release authorization or executable rollback. Configuration history/audit is not a cutover approval. **Owner required:** approved source extract and target snapshot, expected counts/identifier crosswalk and permission mapping, release manifest/migration order, signed go/no-go checklist, rollback plan and isolated rollback target/access. Read-only reconcile source/target counts, identifiers and scoped permissions; owner performs release/rollback. No live migration or write was attempted.

## T19-08-B — BLOCKED

Repository has supabase/baseline, Supabase migrations and drizzle/migrations; schema code alone does not establish migration population reconciliation, release authorization or executable rollback. Configuration history/audit is not a cutover approval. **Owner required:** approved source extract and target snapshot, expected counts/identifier crosswalk and permission mapping, release manifest/migration order, signed go/no-go checklist, rollback plan and isolated rollback target/access. Read-only reconcile source/target counts, identifiers and scoped permissions; owner performs release/rollback. No live migration or write was attempted.

## T19-08-C — BLOCKED

Repository has supabase/baseline, Supabase migrations and drizzle/migrations; schema code alone does not establish migration population reconciliation, release authorization or executable rollback. Configuration history/audit is not a cutover approval. **Owner required:** approved source extract and target snapshot, expected counts/identifier crosswalk and permission mapping, release manifest/migration order, signed go/no-go checklist, rollback plan and isolated rollback target/access. Read-only reconcile source/target counts, identifiers and scoped permissions; owner performs release/rollback. No live migration or write was attempted.

## Additional focus: notification templates, settings, audit

These topics have no separate open ID in the supplied files; do not invent additional test IDs or award certification outside them.

- `/admin/notification-templates` implementation: NotificationTemplates Edit, Preview / test send, Version history, Clone, Publish, Archive/Restore handlers (230-239) call useNotificationAdmin → notification_template_save/publish/archive/clone, notification_template_render_preview and notification_test_send. Canonical storage is notification_templates plus version records/event bindings. SQL implementations in 20260803052847… and 20260803105301… revoke PUBLIC execute and grant authenticated, with server template-management checks. UI buttons carry data-rbac strings, not explicit PermissionGate in this component: **SUSPECT** UI action visibility versus server manage_templates enforcement; inspect global button gating before calling it a confirmed authorization defect. No test-send invoked.
- `/settings/general` GeneralSettings: handleSave → siteSettingSave('general',form), not an inert save. Application settings similarly use siteSettingSave. Read back site_settings(key,value) and server change history. The static schedule screen is the confirmed exception D2-05, not evidence that all settings are placeholders.
- Governed configuration history: config_save/config_retire append before/after, actor and timestamp in config_change_log; config_change_history is authenticated RPC. Master uniqueness is exact-name scoped by baseline unique constraints. Case-insensitive uniqueness is **SUSPECT/specification question**, not asserted as required.
- Workflow versions have instance pinning; policy activation stores rule versions and ADMIN_RULE_ACTIVATED audit. Neither snapshots nor an audit row prove maker-checker approval.
- Unchecked legacy `forms` upserts in FormBuilder:489,602 may desynchronize compatibility consumers. **SUSPECT** pending identification of a still-authoritative legacy reader; not counted as another defect.
- Earlier DEF-E3-68 (scope counts) and DEF-E3-69 (closed-source stale work) remain **SUSPECT** without non-AML scoped fixture checks. Do not infer repair or persistence from earlier tracker text.

## Defects to fix (ordered by impact)

### D2-08 — HIGH: Package setting is presentation configuration, not API/job entitlement enforcement

**Evidence:** `drizzle/migrations/0003_subscription_package_config.sql:28-46; src/hooks/useSubscriptionPackage.ts:17-49; supabase/migrations/20260828060335_ff63422b-090b-4448-ade1-92f045e6db99.sql:166-177`.

**Root cause / expected failure:** Package change writes singleton/history and client hook controls visibility. A concrete bypass is config_save: its authorization uses registry permission only, without consulting the package; disabling a package module does not remove a holder's permission to its governed writes. Worker similarly gates invocation credentials, not subscription state. Thus the expected all-operations-fail-closed behavior is not implemented.

**Smallest safe change:** Introduce a canonical server assert_module_entitled(module) driven by the singleton and versioned package-feature mapping. Invoke it in config_can_write/config_save before mutation and in all module business RPC/edge/job entry points; jobs must skip or reject disabled work before side effects. Preserve core subscription administration recovery access. Add API and worker disabled-module tests; do not merely hide routes.

**Affected IDs:** T19-03-A, T19-03-C.

### D2-06 — HIGH: Assignment RPC accepts nonexistent or out-of-scope work keys

**Evidence:** `supabase/migrations/20260902214425_aaae7194-fa4d-4af8-b25d-2c4835fe5909.sql:424-490; src/hooks/useSupervisoryWork.ts:103-124`.

**Root cause / expected failure:** RPC checks a broad permission union and recognized work-type prefix but never proves the source UUID exists, that the caller can see/assign that source, that its state allows reassignment, or that assignee is eligible. It inserts an assignment for arbitrary syntactically valid UUIDs. Authenticated EXECUTE is explicitly granted; SECURITY DEFINER bypasses underlying row policy protection.

**Smallest safe change:** Before upsert resolve _work_key through an invoker-safe, caller-scoped canonical work resolver; reject missing/invisible/closed rows and require the specific domain assignment permission. Validate active assignee/team within the source regulator/sector. Lock source/assignment and audit only after validation. Do not use the unfiltered definer view as proof of access.

**Affected IDs:** T19-01-A, T19-01-B, T19-01-C.

### D2-03 — HIGH: Policy activation has no independent approval gate

**Evidence:** `src/pages/admin/RuleEditor.tsx:193-200; supabase/migrations/20260804044435_85697be4-efe3-4a8b-932f-fac3af3bdf5c.sql:456-496`.

**Root cause / expected failure:** Shared policy/rule path validates payload and requires a passed sandbox test, then directly activates. It never requires an approved version or excludes the preparer. A user with edit and activate permissions can activate their own policy. Effective dates and version/audit snapshots exist but do not implement approval.

**Smallest safe change:** Add version-specific approval state and approved_by/approved_at. Add submit/approve RPCs with canonical permissions, reject approver=version preparer, and invalidate approval on material edit. In engine_rule_activate, lock version and require approved_version=version and approver<>preparer before setting active_version; runtime must select that approved version. Add explicit Submit for approval and Approve controls instead of relabelling Activate.

**Affected IDs:** T01-04-A, T01-04-B, T01-04-C.

### D2-04 — HIGH: Workflow publish accepts an unvalidated snapshot

**Evidence:** `src/hooks/useWorkflowVersions.ts:73-82; supabase/migrations/20260723062224_cb4c9505-767c-4011-82f6-b2abd1b2fbf3.sql:23-57`.

**Root cause / expected failure:** publish_workflow_version checks workflow_management.publish but only builds/inserts a snapshot and updates the pointer. It does not validate at least one usable step, routing destinations, roles, or maker-checker configuration. Browser validation can be bypassed by calling the granted RPC.

**Smallest safe change:** After authorization, SELECT workflow FOR UPDATE; reject missing/retired workflow. Run canonical server validate_workflow_snapshot(_snapshot) before INSERT: require steps, unique order, valid routes to existing steps/end, resolvable approvers, supported SLA/escalation values and distinct maker/checker where required. Raise 22023 with actionable diagnostics. Compute next version under the same workflow lock to prevent duplicate version races.

**Affected IDs:** T01-05-A, T01-05-B, T01-05-C.

### D2-01 — HIGH: Taxonomy accepts invalid hierarchy and blank names server-side

**Evidence:** `src/hooks/useMasterConfig.ts:89; supabase/migrations/20260828060335_ff63422b-090b-4448-ade1-92f045e6db99.sql:179-208; supabase/baseline/64_constraints_check_fk.sql:82-83,832-833`.

**Root cause / expected failure:** The generic SECURITY DEFINER writer checks permission and mutable columns but not taxonomy semantics. Separate foreign keys allow a category/service sector_id to disagree with its sub_sector_id parent; NOT NULL text permits empty names. Browser validation does not close direct RPC writes. Exact-name uniqueness exists (baseline/60_constraints_pk.sql:52,646,649,667), so missing uniqueness is NOT alleged.

**Smallest safe change:** Before executing config_save for taxonomy, validate the merged old+new payload: IF nullif(btrim(v_candidate->>'name'),'') IS NULL THEN RAISE EXCEPTION 'name_required' USING ERRCODE='22023'; END IF; for categories/services require EXISTS(SELECT 1 FROM sub_sectors WHERE id=(v_candidate->>'sub_sector_id')::uuid AND sector_id=(v_candidate->>'sector_id')::uuid). Prefer equivalent BEFORE INSERT OR UPDATE triggers so every writer is covered; constrain status to the supported vocabulary.

**Affected IDs:** T01-01-B.

### D2-02 — HIGH: Workbook import is non-atomic and ignores dependency insertion failure

**Evidence:** `src/pages/admin/FormBuilder.tsx:543-638`.

**Root cause / expected failure:** Import commits return_templates, individual form_templates and form_versions in separate requests. Later failure leaves earlier records. The form_field_dependencies insert at 632 never checks error; success toast still executes. Invalid cross-sheet rules can therefore be silently lost.

**Smallest safe change:** Replace the multi-request import body with one authenticated form_workbook_import RPC accepting all sheet schemas and dependencies. Enforce form_management.create (and taxonomy scope), validate all sheets first, insert all records and dependencies in one transaction, append audit, revoke PUBLIC/anon EXECUTE and grant authenticated. As an immediate error-reporting patch replace the dependency await with `const { error: depErr } = await supabase.from('form_field_dependencies' as any).insert(depRows); if (depErr) throw depErr;` (this alone does NOT fix partial persistence).

**Affected IDs:** T01-03-B.

### D2-10 — MEDIUM: Retry-now accepts processing and already-succeeded jobs

**Evidence:** `supabase/migrations/20260804104350_d673c1c7-1d97-4192-9e26-e0b3cb5e814d.sql:392-423`.

**Root cause / expected failure:** After operator/justification checks and FOR UPDATE, retry_now unconditionally sets retry_scheduled and clears lease. There is no state guard, so direct RPC calls can replay successful jobs or interfere with an active worker lease. Retaining a fingerprint is good but does not make an invalid state transition safe.

**Smallest safe change:** Immediately after NOT FOUND check: `IF v.status NOT IN ('failed','dead_letter','retry_scheduled','queued') OR (v.leased_until IS NOT NULL AND v.leased_until > now()) THEN RAISE EXCEPTION 'retry_invalid_state' USING ERRCODE='22023'; END IF;` Align allowed states with operator policy and disable UI accordingly; preserve fingerprint.

**Affected IDs:** T19-05-A, T19-05-B, T19-05-C.

### D2-09 — MEDIUM: Run worker now always fails for normal admin sessions

**Evidence:** `src/components/settings/integrations/RetryQueuePanel.tsx:172-178,337-341; supabase/functions/integration-retry-worker/index.ts:35-38; supabase/functions/_shared/workerAuth.ts:40-80`.

**Root cause / expected failure:** Browser invokes the worker with its user JWT and empty body. Worker guard accepts service-role/worker/internal or single-use worker credentials, not a settings.edit user JWT. The displayed admin button therefore receives unauthorized. Scheduled retries are a separate working path.

**Smallest safe change:** Replace browser direct worker invocation with an authenticated `integration_retry_kick` RPC/edge facade enforcing settings.edit, MFA, rate limit and audit. Server schedules a purpose-bound single-use worker kick. Reuse existing worker token issuance infrastructure. Never expose service-role/standing worker token to the browser.

**Affected IDs:** T19-05-A, T19-05-B, T19-05-C.

### D2-07 — MEDIUM: My Work has no claim/delegate/reassign interaction

**Evidence:** `src/pages/MyWork.tsx:56 onward; src/hooks/useSupervisoryWork.ts:103-124`.

**Root cause / expected failure:** My Work only reads useSupervisoryWorkQueue and links to source workspaces; it never imports/calls useAssignSupervisoryWork and exposes no Claim, Delegate or Reassign control. The requested canonical queue assignment journey cannot be performed from this screen.

**Smallest safe change:** After D2-06, add permission- and row-capability-gated Claim / Reassign actions and an assignee/team/note dialog. Claim calls mutateAsync({workKey:item.work_key,assignedTo:currentUserId}); Reassign passes selected officer/team and note. Keep business decisions in source workspace. Invalidate queue on success (hook already does so).

**Affected IDs:** T19-01-A, T19-01-B, T19-01-C.

### D2-05 — MEDIUM: Schedule Settings save/add/delete buttons are inert

**Evidence:** `src/pages/settings/ScheduleSettings.tsx:20-41 and holiday controls in the same component`.

**Root cause / expected failure:** Holidays are a hard-coded 2024 array. Save Changes has no onClick; working-day/time inputs are uncontrolled. The screen has no persistence hook/RPC. A data-rbac attribute is not a permission gate. A real calendar editor exists separately in SlaManager.

**Smallest safe change:** Smallest safe fix: replace the ScheduleSettings body with `<Navigate to="/admin/sla-manager" replace />` (import Navigate from react-router-dom), directing users to the existing Business Calendars editor; remove unused static controls/imports. Alternatively wire controlled fields to governed calendar RPCs and enforce create/manage_config permissions; do not retain a pretend Save button.

**Affected IDs:** T01-06-A, T01-06-B, T01-06-C.

