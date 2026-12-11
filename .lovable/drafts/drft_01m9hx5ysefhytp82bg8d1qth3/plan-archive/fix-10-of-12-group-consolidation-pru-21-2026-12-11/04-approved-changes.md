# Approved changes (override the earlier sections where they differ)

## 1. Currencies — never sum across currencies

- Each member's currency is the reporting currency stamped on its accepted filing (`return_filings.reporting_currency`); where a filing carries none, the governed resolver (`entity_reporting_currency_resolve`) at the period end is used; if neither gives a currency the member's currency is "not recorded".
- For each currency amount, if the summed members report in more than one currency (or one is not recorded), the amount is stored and shown as "Not available: members report in different currencies", naming each member and its currency. No sum is made.
- Every ratio that uses such an amount, directly or through another ratio, is stored and shown with the same reason and members.
- Eliminations are not applied to such an amount. An intragroup exposure recorded in a currency different from the amount's currency is not taken off; the run carries a warning naming it.
- Counts (branches, staff, transactions) are not currency amounts and are still summed.
- This replaces the "follow-up" on mixed currencies in the overview. Conversion between currencies stays out of scope.

## 2. Match by reporting period end date

- The group period shown in the selector keeps its label, but the recompute resolves it to one period end date (the end date `prudential_group_periods` lists for that label) and stores that date on the run.
- A member's figures are taken from its accepted returns whose reporting period ends on that date, whatever the period's label.
- A member with no reporting period ending on that date is skipped and recorded as a warning on the run ("no reporting period ending <date>"); it also counts as missing in the period's data state. A member that has such a period but no accepted version is recorded as "no accepted return".
- If one label covers more than one end date among the members, the latest is used and the run carries a warning listing the others.
- `group_member_ratios` (member figures panel and coverage) uses the same end-date match so the member table and the consolidated figures agree.

## 3. Recompute button permission

- Shown to holders of `prudential_supervision.edit` OR `prudential_supervision.workflow_action`, matching the server rule (`can_manage_financial_group`).
- Built as a `PermissionGate` on `edit` whose fallback is a `PermissionGate` on `workflow_action`, each rendering the same button with its own `data-rbac` marker; the shared `GuardedButton` and `PermissionGate` components are not changed.
- Checked in the browser with an officer holding only `workflow_action`, and a view-only officer who sees no button.

## Added checks

- Section 0 (read-only): groups whose summed members report in different currencies; labels that cover more than one end date; members with no period ending on the group's date.
- Section 1 (rolled back): two members in different currencies give "Not available" for the amount and its ratios, members named; same currency sums; a member matched by end date under a different label is counted; a member with no such period is skipped with a warning.
