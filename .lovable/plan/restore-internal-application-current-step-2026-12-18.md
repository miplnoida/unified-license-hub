# Restore internal application Current Step

## Goal
Show **Current Step** to internal admin/staff users so they can reach the existing authorised application actions. Keep it hidden from applicants, pre-licensees and post-licensees, including direct links.

## Confirmed findings
- Application Details currently labels the staff workflow tab **Review**, not Current Step.
- Its visibility depends on both the internal audience and whether one of four review panels is available. This can hide the tab rather than explain why no action is available.
- The direct-link guard can reset the workflow tab while the dynamic audience is still loading; it waits for portal loading but not audience loading.
- The existing workflow panel reads server-authorised per-step actions and already distinguishes loading, failed reads and missing workflows.
- Manual-review visibility uses a limited status list that excludes `in_progress`. Whether that omission affects the reported application has not been confirmed.

## Implementation
1. Restore one **Current Step** tab for resolved internal users, reusing the existing workflow workspace rather than duplicating action controls. Keep it discoverable even when no action is currently permitted, with a clear loading, unavailable or completed-state explanation.
2. Keep the tab and its contents absent for all external users. Wait for both audience and portal resolution before redirecting an external direct workflow link to Details; preserve valid staff links and staff auto-selection.
3. Preserve the existing workflow actions, manual review, edit-request handling and resubmission notices. Verify the reported application's status and workflow through an authorised read before changing any status-based action eligibility. If a submitted `in_progress` application is affected, distinguish it from an unsubmitted draft using the existing submission marker; do not grant actions merely from its status.
4. Update the earlier all-audiences Current Step rule and related tests to match the new internal-only requirement. Keep applicant Details Preview read-only.

## Regression checks
- Admin and internal staff: Applications → open an application → Current Step. Verify active workflow actions match existing server permissions.
- Verify manual review, pending correction/edit requests, terminal records, absent workflow, loading and failure states without forcing actions or creating workflows from viewing.
- Applicants, pre-licensees, primary/secondary licensees: Applications → View. No Current Step or staff controls; a direct workflow-tab link returns to Details after audience resolution.
- Verify a staff direct workflow link survives slow audience loading.
- Run focused audience, tab visibility and navigation tests, check the build, and exercise the accessible staff and external journeys in the browser. Report any account-specific journey that cannot be verified.

## Technical details and safeguards
Use the canonical `useUserDynamicPermissions.isInternal` audience, not application-module access or hardcoded roles. Reuse the existing `workflow` tab key and `WorkflowPanel`; retain server authorisation, maker-checker separation and record scope. Do not alter saved records, roles, permissions, fees, workflow configuration or database schema. No AML/CFT work is included. Application publishing remains subject to separate approval; this plan does not authorise deployment.
