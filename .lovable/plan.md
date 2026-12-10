# Fix /workflows: same account, same workflow list in every browser

## Confirmed cause (read-only checks this turn)

1. The Approval Workflows list is filtered by the "working regulator", and that choice is remembered only in each browser (`active-regulator-id` in browser storage), not on the account.
2. A browser with no remembered choice gets a fallback. For a Super Administrator the fallback is the first active regulator alphabetically, which is **Apex Commercial Bank Regulatory Authority**. Other admins fall back to their profile regulator, then the first one they manage.
3. Saved workflows per regulator today:

```text
Saint Lucia FSRA ................ 11
QA-B1 Regulator .................. 2
No regulator recorded ............ 5
Apex Commercial Bank RA .......... 0
International Bank Regulators .... 0
```

So a browser that remembers FSRA shows 11 workflows, while a fresh browser lands on Apex and shows "No workflows for Apex…". The empty list is a true answer to the wrong question, with no hint that other regulators hold workflows. The 5 workflows with no regulator are never listed while any regulator is selected.

Not yet done: the two-browser reproduction with the affected admin account. It is step 1 below; I cannot sign in as that account from plan mode.

## Steps

1. **Reproduce** in two separate browser sessions on the preview with the same admin account: one with FSRA remembered, one with clean storage. Record for each the stored preference, the regulator the page resolved, and the workflow IDs and count returned.
2. **Change the list default** so it no longer depends on the browser:
   - The list loads every workflow the account is authorised to read (the server's access rules decide, unchanged), in both browsers.
   - Each workflow shows its regulator; workflows without one are labelled "No regulator".
   - A "Regulator" filter above the list starts on "All regulators" on every visit and is not remembered. Choosing a regulator narrows the list.
   - The working regulator stays, but only decides which regulator a **new** workflow belongs to and which sectors/categories/services the create dialog offers. Its note text is updated to say so.
3. **Clear states instead of a misleading empty list**:
   - Loading shown until both the regulator setup and the workflow read have finished.
   - Read failures (regulators, regulator authority, workflows) show an error with Retry, never an empty list.
   - Empty wording distinguishes "no workflows exist for your account" from "none match the selected regulator filter" (with a "Show all regulators" action).
4. **Tests**: default list is identical with and without a remembered regulator; filter narrows correctly; no-regulator workflows appear under "All"; error and loading states render; creation still uses the working regulator.
5. **Verify** in the two browser sessions after fresh sign-in and reload: same workflow IDs and same count. Report cause, fix and evidence in `.lovable/reviews/workflows-list-consistency-2026-12-10.md`.

## Unchanged

Regulator records, workflow ownership, roles, permissions, server-side access rules, and the remembered working regulator on other configuration screens. No database change.

## Technical details

- `src/pages/workflows/WorkflowList.tsx`: list source becomes `useWorkflows(null, …)` (already issued as `allWorkflowsForRecovery`); add local `regulatorFilter` state (`'all'` default, Select values `'all'` / `'none'` / id); derive visible rows and badge count from it; resolve regulator names from `regulators`; surface `useRegulator` load errors.
- `src/contexts/RegulatorContext.tsx`: expose `error`/`refetch` for the regulators and managed-scope queries (currently swallowed) so the page can show them.
- New pure helper `src/lib/workflowListScope.ts` (filtering + empty-state reason) with unit tests.
- `WorkingRegulatorBar` on this page gets `note="New workflows on this screen belong to this regulator."`
- Verification needs a signed-in admin session; if sign-in is unavailable to me, the check is handed to you with the exact IDs to compare.
