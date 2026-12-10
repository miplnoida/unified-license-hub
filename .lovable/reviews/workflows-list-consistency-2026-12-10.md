# Approval Workflows list differs between browsers — 10 Dec 2026

## Confirmed cause (read-only)
- `/workflows` filtered its list by the working regulator, remembered per browser only (`active-regulator-id` in browser storage).
- With nothing remembered, a Super Administrator fell back to the first active regulator alphabetically (Apex Commercial Bank Regulatory Authority, 0 workflows); other admins to their profile regulator, then the first managed one.
- Saved workflows: FSRA 11, QA-B1 2, no regulator 5, Apex 0, International Bank Regulators 0 (18 total). The 5 without a regulator were never listed while a regulator was selected.
- Server read rule on `approval_workflows` (`workflow_config_read` → `can_read_approval_config`) is not regulator-specific, so the difference came only from the browser-side filter.

## Fix (screen only; no database, role, permission or ownership change)
- List = every workflow the account may read; regulator shown on each row; "No regulator" labelled.
- Regulator filter starts on "All regulators" on every visit (kept in the page address, not in browser storage).
- Working regulator on this screen decides only new workflows and the create dialog's sectors; the edit dialog offers the sectors of the workflow's own regulator.
- Loading, failed regulator read and failed workflow read each have their own message with Retry; "none exist" and "none match the filter" are worded differently.
- Files: `src/lib/workflowListScope.ts`, `src/pages/workflows/WorkflowList.tsx`, `src/contexts/RegulatorContext.tsx`, `src/AGENTS.md`.

## Evidence
- Tests: `workflowListScope.test.ts` (6), `batch1RegulatorWorkflow.test.tsx` (10, two new), related workflow tests — 32 passed. Build OK.
- NOT DONE: two signed-in browser sessions. No admin sign-in is available to the agent (QA sign-in refused earlier; the owner's genuine account is not to be used).

## Expected result for the owner's two-browser check (account that can read workflow configuration)
Count 18 with "All regulators" in both browsers. IDs:
4e7d0620, 0ef0556b (QA-B1); 7e9e0fc2, d2590edc, 24d71346, 2b5fdc86, 10238551, c8980ebd, 490130a8, 26f898d0, aceb712a, f42f76d0, 612fa1b5 (FSRA); 65a8757e, 8b12784b, fde5aad6, a48b4069, c4f93316 (no regulator).
