# S7 - profile visibility: readiness (NOT READY TO APPLY)

Status on 2 Dec 2026: classification below is a first pass produced from the source and live definitions. The final SQL, screen changes, authorization tests and executable rollback are **not written yet**. Nothing has been applied.

## Current read rules on profiles (live)
- Users can read own profile - stays
- Admins can read all profiles (Super Administrator and admin) - to be replaced by Super Administrator only
- Internal staff can read profiles for triage (every internal level, every row, every field) - to be removed

## Owner conditions (2 Dec 14:57 IST) the final design must meet
- No lookup that returns a profile merely because its id was supplied; access is checked against the business record or workflow.
- Only the fields a display needs; no email or institution name unless required.
- Assignment pickers return eligible employees for the assignment context only.
- Definer functions: explicit authorization, fixed search path, restricted execution.
- The 11 views keep their record restrictions.
- All service-rights profile readers reviewed.

## Screen and hook readers (first pass, by pattern; each still needs a manual check)

Totals: name display for a record: 33; list / picker / search: 15; single account by id - review: 3; institution members list: 2; own profile (unchanged): 2; write (not affected by read rule): 2; count: 1

| Reader | Fields requested | First-pass class |
|---|---|---|
| `components/applications/ApplicantLicenseeIdentity.tsx`:50 | full_name, email | name display for a record |
| `components/applications/ApplicantLicenseeIdentity.tsx`:81 | id, email | name display for a record |
| `components/applications/ApproverDecisionView.tsx`:66 | full_name, email | name display for a record |
| `components/applications/CaseSnapshotFields.tsx`:38 | full_name, email | name display for a record |
| `components/applications/DecisionReadySummary.tsx`:144 | full_name, email | name display for a record |
| `components/applications/WorkflowPanel.tsx`:484 | id, full_name, email | name display for a record |
| `components/audit/ChangeHistoryDrawer.tsx`:194 | id, full_name, email | name display for a record |
| `components/audit/ReturnHistoryDrawer.tsx`:126 | id, full_name, email | name display for a record |
| `components/collab-review/CollaborativeReview.tsx`:93 | id,full_name,email | name display for a record |
| `components/complaints/ComplaintInvestigationTab.tsx`:68 | id, full_name, email | name display for a record |
| `components/complaints/WorkflowActionPanel.tsx`:288 | id, full_name, email | list / picker / search |
| `components/dashboard/widgets/index.tsx`:133 | * | count |
| `components/entity-detail/PrimaryUserCard.tsx`:49 | id, full_name, email, user_type, licensee_id | single account by id - review |
| `components/entity-detail/PrimaryUserCard.tsx`:67 | id, full_name, email, user_type, licensee_id | institution members list |
| `components/entity-detail/PrimaryUserCard.tsx`:79 | id, full_name, email, user_type, licensee_id | list / picker / search |
| `components/entity-detail/WebUsersTab.tsx`:65 | * | institution members list |
| `components/fit-and-proper/FpDeterminationsPanel.tsx`:223 | id, full_name, email | name display for a record |
| `components/returns/ReturnWorkflowPanel.tsx`:350 | id, full_name, email | name display for a record |
| `components/shared/ActingOnBehalfOfBanner.tsx`:65 | id, full_name | name display for a record |
| `contexts/AuthContext.tsx`:190 | two_factor_enabled | name display for a record |
| `hooks/useAmlSupervision.ts`:402 | id, full_name | name display for a record |
| `hooks/useCorrespondence.ts`:323 | id, full_name, email, licensee_id | list / picker / search |
| `hooks/useDmsDocuments.ts`:83 | id, email | name display for a record |
| `hooks/useEmployeeApprovers.ts`:48 | id, full_name, email, department, user_type, status | list / picker / search |
| `hooks/useFormTemplates.ts`:1498 | id | list / picker / search |
| `hooks/useLicenseeMetrics.ts`:74 | licensee_id, entity_name | single account by id - review |
| `hooks/usePeopleAccess.ts`:111 | id, full_name, email, department, status | list / picker / search |
| `hooks/useReturnsManagement.ts`:199 | licensee_id | own profile (unchanged) |
| `hooks/useRoles.ts`:296 | id, role_id | list / picker / search |
| `hooks/useSupervisoryFinding.ts`:134 | id, full_name, email | name display for a record |
| `lib/authHelpers.ts`:132 | full_name | name display for a record |
| `lib/authHelpers.ts`:282 | * | single account by id - review |
| `lib/licenseeOptions.ts`:82 | id, entity_name | name display for a record |
| `lib/ppocUsers.ts`:81 | id, full_name, email, user_type, role, status, licensee_id, role_id | list / picker / search |
| `lib/ppocUsers.ts`:175 | id, full_name, email, role, user_type, status | name display for a record |
| `pages/Profile.tsx`:49 | licensee_id, user_type | own profile (unchanged) |
| `pages/admin/ApprovedLicensees.tsx`:64 | id, full_name, email | list / picker / search |
| `pages/admin/AuditLogs.tsx`:83 | id, email, full_name | name display for a record |
| `pages/admin/FpCommittees.tsx`:56 | id, full_name, email | name display for a record |
| `pages/admin/FpCommittees.tsx`:67 | id, full_name, email | list / picker / search |
| `pages/admin/ManageLicensees.tsx`:166 | id, full_name, entity_name | name display for a record |
| `pages/admin/PpocManagement.tsx`:84 | id, full_name, email | name display for a record |
| `pages/admin/SupportQueue.tsx`:98 | id, full_name, email | list / picker / search |
| `pages/admin/UserManagement.tsx`:153 | * | list / picker / search |
| `pages/admin/UserManagement.tsx`:331 | (write) | write (not affected by read rule) |
| `pages/admin/UserManagement.tsx`:399 | (write) | write (not affected by read rule) |
| `pages/applications/ApplicationQueue.tsx`:145 | id, full_name, email, role | list / picker / search |
| `pages/complaints/ComplaintDetail.tsx`:128 | full_name, email, user_type | name display for a record |
| `pages/complaints/ComplaintsList.tsx`:274 | id, full_name, email | name display for a record |
| `pages/coordination/CoordinationDetail.tsx`:115 | id, full_name, email | name display for a record |
| `pages/delegation/DelegationRules.tsx`:68 | id, full_name, email | list / picker / search |
| `pages/documents/DocumentStore.tsx`:108 | id, email | name display for a record |
| `pages/entity/returns/CreateReturnPage.tsx`:40 | licensee_id, entity_name | name display for a record |
| `pages/fpa/FpaCommittee.tsx`:395 | id, full_name, email | name display for a record |
| `pages/fpa/FpaCommittee.tsx`:468 | id, full_name, email | list / picker / search |
| `pages/fpa/FpaTraining.tsx`:81 | id, full_name, email | name display for a record |
| `pages/licenses/LicensesList.tsx`:162 | id, entity_name, full_name | name display for a record |
| `pages/supervision/ThematicReviewDetail.tsx`:74 | full_name,email | name display for a record |

## Views that read profiles under the reader's rights (all 11 are security-invoker)

| View | Profile aliases | Profile fields used |
|---|---|---|
| report_view_applications | op, p | email, entity_name, full_name |
| report_view_complaints | c, cp, ip | email, entity_name, full_name |
| report_view_compliance_returns | hp | entity_name, full_name |
| report_view_licenses | ap, hp | email, entity_name, full_name |
| report_view_payments | ap, up | email, entity_name, full_name |
| supervisory_management_assurance_matter | a, b, d, prv | entity_name, full_name |
| v_conduct_action_state | p | full_name |
| v_conduct_investigation_state | p | full_name |
| v_conduct_work_items | p, r, s | entity_name, full_name |
| v_enforcement_case_state | pa, pr | email, full_name |
| v_return_filing_workflow_state | b, pr | entity_name, full_name |

## Backend functions reading profiles with service rights (count of reads per function; review pending)

- `supabase/functions/_shared/qa-suppression.ts:3`
- `supabase/functions/_shared/return-notification-payload.ts:1`
- `supabase/functions/application-acknowledgement/index.ts:1`
- `supabase/functions/approve-pre-licensee/index.ts:5`
- `supabase/functions/bootstrap-break-glass-admin/index.ts:1`
- `supabase/functions/bulk-intake/index.ts:1`
- `supabase/functions/cert-v2-user-fixtures/index.ts:2`
- `supabase/functions/complete-password-change/index.ts:2`
- `supabase/functions/create-web-user/index.ts:1`
- `supabase/functions/dispatch-notification-event/index.ts:5`
- `supabase/functions/get-licensee-registration/index.ts:2`
- `supabase/functions/list-web-users/index.ts:1`
- `supabase/functions/manage-web-user/index.ts:4`
- `supabase/functions/perform-registration-workflow-action/index.ts:1`
- `supabase/functions/preview-decision-documents/index.ts:1`
- `supabase/functions/register-pre-licensee/index.ts:1`
- `supabase/functions/send-correspondence/index.ts:2`
- `supabase/functions/send-notification/index.ts:1`
- `supabase/functions/sign-license-certificate/index.ts:1`
- `supabase/functions/toggle-user-status/index.ts:3`
- `supabase/functions/verify-and-submit/index.ts:1`

Database definer routines that read profiles: 148 (list and per-routine exposure review pending).

## Known operational impact
- 50 active staff; 1 has a regulator on the profile and 21 active portfolio rows exist, so scoped account lists will be empty for most staff until regulators are assigned (see scope-transition checklist).
- Any name column that is not moved to a record-bound lookup will show blank for staff other than Super Administrators.

## Still to produce before approval
1. Manual confirmation of every row above and the field list per display.
2. Record-bound lookup and context-bound picker SQL, with grants.
3. View changes that keep record restrictions.
4. Screen changes.
5. Authorization tests in a cancelled transaction.
6. Executable rollback.
