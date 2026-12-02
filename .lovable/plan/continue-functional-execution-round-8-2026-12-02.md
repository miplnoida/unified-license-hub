# Continue functional execution (round 8)

You are in plan mode, so nothing can be changed or tested until this is approved. This is the short list of what runs on approval, not a new completion plan. All standing safeguards stay as they are.

Baseline: 80 PASS / 31 Partial / 8 Blocked / 226 Not tested / 24 Frozen.

## 1. Certification records
- Enter T07-02-A and T07-02-C (EV-E4-24) in the workbook, tracker, execution queue and evidence register, and reconcile the Service catalogue feature and the portal-access journey.
- Record the first-time Primary User provisioning (EV-E4-23).
- Assess DEF-E3-26, DEF-E3-51 and DEF-E3-80 against their full acceptance criteria; close only the ones whose every criterion has browser evidence, otherwise state what is still missing.

## 2. Institution portal testing (qa-e3-primary session)
Attempt every case this account can reach, in this order, updating records every 10-15 cases:
- T07-07-A/B/C cross-entity and pre-licence boundary
- T07-05-A/B/C deadlines and Fit & Proper workspace
- T07-03-A/B/C membership and access letter (submission side only; no request is decided, Primary User replacement hold unchanged)
- T07-04-A/B/C delegated preparation and signing (as far as one Primary User allows)
- T07-06-A/B/C examination and enforcement response
- Institution-side parts of My Institution, obligations, correspondence, notifications, profile and documents cases in T16, T17 and T19-04-B
- Institution steps of the returns and post-licence journeys, as far as existing QA-B1 setup allows

Cases that need a second institution user, a staff decision or missing setup are attempted up to that point and left Partial with the reason.

## 3. Web Users listing (DEF-E4-30)
Confirmed cause (read-only checks this turn): it is a permission mismatch, not a stale query or mapping fault.
- The tab reads the accounts table directly. That table is only readable by staff holding one of the old-style roles; qa-e4-admin holds none, so the list comes back empty with no error.
- The new account is correctly stored: linked to QA-E3, type Primary, one approved membership.
- An empty list makes the tab offer "Create Primary User". The server still refuses a second Primary User, so duplicate prevention is intact.

Fix:
- Load the tab's users through the existing permission-checked user list service (already requires user-management view permission), narrowed to the one institution.
- If the list cannot be loaded, show a clear "could not load users" message and offer no create button, instead of treating it as "no users".
- Add a test for: Primary User shown, create-Primary not offered when one exists, load failure offers nothing.
- Retest in the browser as qa-e4-admin on QA-E3 with reload. No second Primary User is created.

This needs one small backend change (see Technical details). Approving this plan approves that change only.

## 4. QA prerequisites (prepared, not applied)
Write exact normal-screen steps into the prerequisites file for:
- QA-B1 post-licence services: renewal, variation, surrender and any other service the open cases name, reusing existing form and workflow templates.
- QA-sector returns: return types, periods, frequencies, deadlines, validation rules and submission workflow.
Anything that cannot be confined to QA-B1 is listed separately for your approval and not applied.

## 5. Journeys
Push the four priority journeys as far as the institution side allows now; staff-side steps wait for the other four QA staff accounts.

## 6. Report
Newly passed cases, completed features and journeys, defects fixed, evidence references and new totals.

## Technical details
- `src/components/entity-detail/WebUsersTab.tsx`: replace the direct `profiles` read with `list-web-users`, passing the institution id; distinguish load error from empty result; `hasPrimary` derived from the returned rows.
- `supabase/functions/list-web-users/index.ts`: accept an optional `licensee_id` and return only that institution's accounts when given. Existing `user_management.view` gate unchanged; behaviour without the parameter unchanged. Rollback: redeploy the previous file.
- No table, policy, role or data change. `create-web-user` duplicate-Primary refusal is untouched.
- Noted, not changed: `list-web-users` returns all accounts to any holder of user-management view without regulator scoping; logged for the consolidated approval request rather than widened or narrowed here.
