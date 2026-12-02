# EV-E4-27: DEF-E4-30 Web Users listing fix (2 Dec 2026)

Cause (confirmed): the institution Web Users tab read the accounts table directly; that table is readable only by staff with one of the older role types, so other authorised staff got an empty list with no error and the tab offered "Create Primary User".
Fix: the tab reads through the permission-checked `list-web-users` service narrowed to the institution; a failed read shows "could not be loaded" and offers no create button.

- Service change deployed 14:35 UTC: optional `licensee_id`; behaviour without it unchanged; `user_management.view` gate unchanged. Rollback: redeploy the previous `supabase/functions/list-web-users/index.ts` (previous version in git).
- Read-only check as qa-e4-admin: service returns exactly one account for QA-E3 (Ms. Marcia Joseph, primary, active); invalid id refused (400). As the institution user: 403.
- `webusers.py`, `out.txt`: as qa-e4-admin the Licensee Web Users page lists the Primary User against QA-E3. The institution record page itself is "Access Denied" for qa-e4-admin (no Licence Holders access), so the tab was NOT retested in the browser.
- Tests: `src/test/webUsersListing.test.ts` (5). No second Primary User was created; `create-web-user` duplicate refusal untouched.
