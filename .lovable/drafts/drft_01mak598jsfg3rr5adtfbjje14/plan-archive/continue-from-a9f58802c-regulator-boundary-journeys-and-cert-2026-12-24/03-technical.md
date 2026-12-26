## Technical details

- New migration `0333`: add `application_regulator_covered(_user, _application_id)`, using the regulator from `application_responsibility_scope` against `sec_user_regulators` plus active named-regulator role scopes. Fail closed when either side is unknown. Replace the null-regulator branch from `0331`: resolve the regulator from the form version's template or the workflow, otherwise refuse everyone but a Super Administrator and list the application for resolution.
- Call it inside `application_within_responsibility`, before the "never had a responsibility" early return. This covers `can_read_application`, `can_mutate_application`, `perform_workflow_transition`, workflow instances, payments, documents and approval history. Applicant and external paths return earlier and stay unchanged.
- `application_read_all` currently returns true from permission alone and bypasses the row check. Limit it to Super Administrators, with a set-based path for staff so list speed holds. Record `get_application_list_page`, the queue and dashboard counts with the same volume before and after.
- `application_assignee_eligible`: remove the branch that treats an officer with no regulator as eligible.
- Review the 90 or so owner-rights routines that read applications without the shared check, and the edge functions that use the service role. Add the check wherever staff can reach application data, including aggregates, exports and file access; record the rest with the reason. Trusted jobs with no signed-in actor keep working.
- Notifications: filter staff recipients with the same function when recipients are resolved.
- New `supabase/tests/regulatory/application_regulator_boundary.sql`, rollback-only, including direct API reads, counts and actions as each officer, Finance, approver, applicant and a multi-regulator officer with and without the needed permission.
- Rollback: save the previous definitions first, then replay forward and back on a separate copy, not on the draft data that holds the evidence.
- Evidence goes in `.lovable/reviews/staff-sectors/`, with one result row per case ID.
