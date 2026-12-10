# APP-2026-002027 could not be submitted — required form pinned to a withdrawn version (2026-12-10)

## Cause (read-only checks)
- Application `062e7108-f353-4560-99d0-bd4eed2b6dc8`: status `in_progress`, `submitted_at` NULL (never submitted).
- Payment `ccb02dbd…`: offline, 50 XCD, `pending_verification`, 1 proof; fee record outstanding 50.00 — meets the submission payment rule. Finance verification is not a submission condition.
- Requirement `f721502c…` (form "AI Degradation form Dec-12-2026-ARTI") was pinned to version `4dfce948…` (status draft, never published). The application was re-pinned on 2026-12-08 to published version `a82d1c43…` (`repinned_after_archive`), and the applicant's answers are saved on that version. The requirement row did not follow, so `application_reconcile_form_requirements` could never match it and `submit_application` would raise REQUIRED_FORMS_INCOMPLETE.
- Scope: 1 unsubmitted application had a requirement on an unpublished version.

## Changes
1. Data repair (owner approved "Yes, repair it", 2026-12-10 10:53 UTC):
   `UPDATE public.application_form_requirements SET form_version_id='a82d1c43-8c4d-4e27-bb40-e80729295ea6', updated_at=now() WHERE id='f721502c-8337-4ebd-9e42-dea434a6b5d0' AND application_id='062e7108-f353-4560-99d0-bd4eed2b6dc8' AND form_version_id='4dfce948-343f-4fd9-ada0-738a50b71b49';`
   Rollback: set `form_version_id` back to `4dfce948-343f-4fd9-ada0-738a50b71b49` on that row.
2. Migration `0097_requirement_follows_held_form_version` (rollback `rollback-0097.sql`): trigger on `application_form_versions` moves a not-yet-complete requirement to the newly active held version.
3. Staff screen: approval conditions and case header refresh after checks run, a sufficiency decision, an accepted exception, or an information request opening/closing.

## Evidence
- Read-back: requirement on `a82d1c43…`, held active `a82d1c43…`, trigger enabled.
- Rolled-back trial: superseding the held version and activating `5cb41cce…` moved the requirement to `5cb41cce…`; transaction rolled back (CHECK_PASSED_ROLLED_BACK).
- Not done: the applicant has not pressed Submit; no signed-in browser check.
