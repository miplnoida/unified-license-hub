# Bulk intake controls (DEF-E4-56) and continued closure

## Decision recorded
The current restriction stays: a bulk intake row may name another person only when the staff member covers every regulator of that person's institution, or is a Super Administrator. A person with no institution is refused. New applicants keep the normal registration and submission route. No assisted-filing exception is built; any future one needs explicit authorization, verified applicant identity and a full audit trail, and would come to you as a separate proposal.

DEF-E4-56 stays Fixed - Verification Pending until signed-in permitted and refused uploads are checked on screen.

## The five confirmations (read today, 11:00 UTC)

| # | Requirement | Result | What I found |
|---|---|---|---|
| 1 | Dedicated permission | Not met | The upload service asks for the complaint "create" permission, while the screen opens on the application module. So complaint staff can call it directly and application staff can open a screen that refuses them. No bulk-intake permission exists. Logged as DEF-E4-57. |
| 2 | All-regulators rule on the server | Met in code, not yet checked signed-in | The service asks the database rule that requires the officer's regulators to include every regulator of the institution; an institution with no regulator is covered by nobody but a Super Administrator. A failed check counts as not covered. |
| 3 | Super Administrator actions audited | Partly | One batch entry is written on commit with the officer and the counts. It does not list the applicants, does not say Super Administrator authority was used, and a failed write is ignored. No batch has ever been committed, so there is no entry to inspect. Logged as DEF-E4-58. |
| 4 | Officer and applicant both recorded | Partly | The application stores the applicant and stores the officer as assigner. But the per-application "created" audit entry names the applicant as the actor, because the service writes with backend rights. Part of DEF-E4-58. |
| 5 | Maker-checker separation | Not confirmed | Bulk intake assigns each new draft to the officer who filed it, and I found no rule in the application decision step that stops that officer from deciding it later. The existing separation rule is used by supervisory, enforcement and registry decisions, not by this path. Logged as DEF-E4-59. |

## Changes (no redesign; service code only unless marked)

1. DEF-E4-57, permission
   - Now: move the service gate to the application module's existing "create" permission so screen and service agree and complaint-only staff are refused.
   - For your approval (database): add a dedicated "bulk intake" permission under the application module, granted to no role by default, then point both screen and service at it. Exact SQL and rollback will be in the approval note.
2. DEF-E4-58, audit
   - Write one audit entry per created application with the submitting officer as actor, the applicant, the institution, and the authority used (own account / regulator scope / Super Administrator).
   - Make the batch entry list every application and applicant, flag Super Administrator use, and report a failed audit write to the officer instead of ignoring it.
   - The existing "created" entry is left as is; history is not rewritten.
3. DEF-E4-59, separation
   - First confirm, with a read of the decision routines, whether any existing rule already blocks the filing officer.
   - Stop assigning the new draft to the filing officer; it stays unassigned for normal allocation.
   - Refuse a decision on an application by the officer recorded as its bulk filer, in the application decision service. If this needs a database guard, it goes to you for approval first.
4. Tests: one per rule above (permission gate, audit content, self-decision refused), beside the 7 existing bulk intake tests.
5. Verification: signed-out refusal immediately; signed-in permitted and refused uploads when a QA staff session exists. Nothing is marked closed before that.

## Then, in priority order
1. Reconcile the next deep scan against the saved code and act on the remaining open Criticals: second sign-in enforcement on data (DS-2 stage 4) and invited-account matching (N1), both awaiting your approval with exact SQL.
2. Signed-in negative and positive checks for every Fixed - Verification Pending item, as soon as a QA session exists.
3. Functional blockers: workflow final approval, Institution 360, notifications, Web User deletion, correspondence refresh.
4. S7 profile visibility: finish statement, screen changes, tests and rollback.
5. Certification cases that need only the Primary User or applicant accounts.

## Still blocking
- I cannot open a named QA session; a workspace owner or admin must send the message, or you sign in to the preview as `qa-e4-admin@qa.olras.invalid` and tell me.
- GitHub's own pipeline result cannot be read from here.

## Untouched
Existing applications and other business records, Apex memberships, Primary User containment, regulator assignments, the AML/CFT functional freeze. No email is sent.

## Technical details
- Service: `supabase/functions/bulk-intake/index.ts`, rule in `onBehalf.ts`; gate currently `requireUserPermission(req, "complaint_management", "create")`; route gate `application_management` in `adminRoutes.tsx` and `permissionModules.ts`.
- Scope rule: `sec_actor_covers_entity(_actor, _entity_id)` = Super Administrator, or `sec_entity_regulators` non-empty and contained in `sec_user_regulators`.
- Audit: `tg_applications_audit` uses `COALESCE(auth.uid(), NEW.applicant_id)`, so backend-rights inserts attribute to the applicant; the batch entry is `application.bulk_intake` in `audit_logs` (0 rows today).
- Separation: `maker_checker_evaluate` is not called from `perform-workflow-action`; insert sets `assigned_to = assigned_by = officer`.
