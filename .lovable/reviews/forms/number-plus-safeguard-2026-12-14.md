# Numeric plus safeguard — 2026-12-14

## Rule
Number-entry fields must not accept a plus sign, regardless of typing, paste, drop or native text insertion. Telephone plus signs and configured negative amounts remain valid. Existing saved and settled records are unchanged.

## Change and cause
Renderer-specific key/paste safeguards existed, but the shared Input had none: other numeric controls could omit them and alternative insertion methods were not covered. Input now composes caller handlers with key, before-input, paste and drop refusal, also covering numeric/decimal input modes. The raw complaint SLA number input now uses Input. Digit-only identity controls already discard non-digits. StudioKit TextField delegates to Input.

## Verification
- 20 tests passed across numeric input, existing sign rules, date controls and form preview validation.
- Browser mounted the real shared controls at the running dev server: repeated plus keys, clipboard events and drop events refused for member count, table quantity, signed profit and decimal amount. Native text insertion refused. Ordinary digits, Backspace, ArrowUp stepping and telephone plus preserved. No runtime errors.
- Signed-in applicant page from the screenshot was not exercised; shared-control checks are not an end-to-end application certification.
- Build OK. No approval, email, role, business data, configuration or backend change.

## Code-read screen inventory
This inventory is code-read coverage, not signed-in execution. Each listed file was read to identify its numeric controls and shared Input import or wrapper. Application table inputs are dynamically typed and were additionally read in FormRenderer. New Application, ApplicationForms, PostLicenseApplicationForms and FormPreview delegate to FormRenderer; registration delegates to RegistrationStepRenderer. Both renderers already had their own sign rules and now inherit the insertion-method safeguard too.

| File | Static numeric controls | Rule coverage |
| --- | ---: | --- |
| `src/pages/Login.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/DecisionAuthorityManager.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/DecisionOptions.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/admin/FeeManagement.tsx` | 4 | Shared Input numeric safeguard |
| `src/pages/admin/FormBuilder.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/admin/FpCommittees.tsx` | 3 | Shared Input numeric safeguard |
| `src/pages/admin/FpScreeningConfigs.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/FpSectorDecisionRules.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/LicenseAppealPanels.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/MasterDataManagement.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/admin/NotificationEvents.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/admin/PermissionCatalogTab.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/admin/RegistrationFormBuilder.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/ReturnConfiguration.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/RfiAutoRules.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/RuleEditor.tsx` | 14 | Shared Input numeric safeguard |
| `src/pages/admin/SlaManager.tsx` | 3 | Shared Input numeric safeguard |
| `src/pages/admin/SufficiencyRuleSets.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/SupervisoryCalculationConfig.tsx` | 4 | Shared Input numeric safeguard |
| `src/pages/admin/SupervisoryPlanTemplates.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/correspondence/RoutingRulesAdmin.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/fpa/FpaCommittee.tsx` | 6 | Shared Input numeric safeguard |
| `src/pages/fpa/FpaIndividualProfile.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/fpa/FpaInvitationTracker.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/fpa/FpaScreening.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/fpa/FpaSectorRules.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/prudential/FinancialGroupProfile.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/prudential/PrudentialTaxonomyAdmin.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/prudential/StressIndicatorsAdmin.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/public/DeclarationLanding.tsx` | 1 | Digits-only onChange |
| `src/pages/returns-mgmt/PrudentialAnalytics.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/returns-mgmt/PrudentialThresholds.tsx` | 3 | Shared Input numeric safeguard |
| `src/pages/settings/CaptchaSettings.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/settings/CurrencySettings.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/settings/DataManagementSettings.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/settings/EmailSmsSettings.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/settings/IntegrationSettings.tsx` | 5 | Shared Input numeric safeguard |
| `src/pages/settings/LicenseExpirySettings.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/settings/SecuritySettings.tsx` | 5 | Shared Input numeric safeguard |
| `src/pages/supervision/BreachInbox.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/workflows/WorkflowList.tsx` | 4 | Shared Input numeric safeguard |
| `src/pages/reports/components/filters/DynamicReportFilters.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/complaints/escalations/EscalationRulesAdmin.tsx` | 4 | Shared Input numeric safeguard |
| `src/pages/complaints/escalations/RuleCard.tsx` | 4 | Shared Input numeric safeguard |
| `src/pages/admin/conduct/MonitoringRules.tsx` | 3 | Shared Input numeric safeguard |
| `src/pages/admin/conduct/TriageRules.tsx` | 2 | Shared Input numeric safeguard |
| `src/pages/admin/returns/CutoffConfigPage.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/returns/DueDatesPage.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/returns/LateFeesPage.tsx` | 4 | Shared Input numeric safeguard |
| `src/pages/admin/returns/NotifTemplatesPage.tsx` | 1 | Shared Input numeric safeguard |
| `src/pages/admin/returns/ReturnConfigsPage.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/appeals/AppealPanelMembersDialog.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/applications/FeeComponentsPanel.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/complaints/ConductClassificationCard.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/complaints/WorkflowActionPanel.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/data-grid/GridFilterBar.tsx` | 2 | Shared Input numeric safeguard |
| `src/components/entity-detail/ReinsuranceTab.tsx` | 2 | Shared Input numeric safeguard |
| `src/components/entity-detail/RiskRatingsTab.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/form-builder/FieldProperties.tsx` | 12 | Shared Input numeric safeguard |
| `src/components/form-renderer/FormRenderer.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/payments/ApplicationFinancePanel.tsx` | 2 | Shared Input numeric safeguard |
| `src/components/prudential/FormulaBuilder.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/prudential/GroupMemberFields.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/prudential/MethodologyRulesEditor.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/registration-builder/FieldEditor.tsx` | 6 | Shared Input numeric safeguard |
| `src/components/registration/RegistrationStepRenderer.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/prudential/examination/ScopingMemoPanel.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/prudential/examination/TeamPanel.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/prudential/examination/WorkpapersPanel.tsx` | 4 | Shared Input numeric safeguard |
| `src/components/prudential/payments/IncidentsPanel.tsx` | 3 | Shared Input numeric safeguard |
| `src/components/prudential/payments/OperatorDialog.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/prudential/payments/RetailPaymentsPanel.tsx` | 2 | Shared Input numeric safeguard |
| `src/components/complaints/investigation/AllegationsRegister.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/complaints/outcome/RedressPanel.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/complaints/public-intake/StepsNarrative.tsx` | 5 | Shared Input numeric safeguard |
| `src/components/complaints/triage/TriagePanel.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/admin/calculation/DimensionPolicyEditor.tsx` | 2 | Shared Input numeric safeguard |
| `src/components/admin/calculation/FactTransformEditor.tsx` | 4 | Shared Input numeric safeguard |
| `src/components/admin/calculation/MaterialityEditor.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/admin/calculation/QuestionParticipationEditor.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/admin/operating-structure/PanelsCommitteesTab.tsx` | 2 | Shared Input numeric safeguard |
| `src/components/admin/returns-config/DefinitionFormsDrawer.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/admin/returns-config/FormChecksPanel.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/admin/returns-config/ObligationRulesPanel.tsx` | 2 | Shared Input numeric safeguard |
| `src/components/admin/returns-config/ReturnDefinitionsPanel.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/admin/rule-engine/RuleTesterPanel.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/admin/supervisory-assessment-programme/ProgrammeEditorDialog.tsx` | 4 | Shared Input numeric safeguard |
| `src/components/admin/supervisory-assessment-programme/TriggerEditorDialog.tsx` | 1 | Shared Input numeric safeguard |
| `src/components/admin/supervisory-methodology/QuestionEditorDialog.tsx` | 2 | TextField → StudioKit → shared Input |
| `src/components/admin/supervisory-policy-profile/EvidencePolicyRuleEditor.tsx` | 3 | Shared Input numeric safeguard |
| `src/components/admin/supervisory-methodology/studio/DimensionEditorDialog.tsx` | 2 | TextField → StudioKit → shared Input |
| `src/components/admin/supervisory-methodology/studio/MetadataEditorDialog.tsx` | 1 | TextField → StudioKit → shared Input |

## Server/background boundary
This is an input-interaction change, not a new data-validation boundary. verify-and-submit delegates to submit_application with caller ownership/status enforcement; register-pre-licensee accepts structured registration answers. These paths were read, not changed or exercised. No database function or background job inserts keyboard characters, and no claim of server-side plus-string refusal is made. No new schema constraint was added; existing server validation and permission rules stay unchanged.
