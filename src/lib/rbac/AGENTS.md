# src/lib/rbac

- Assigning or removing roles on accounts is authorised only by `role_management.assign_role` (ordinary roles, strict scope; protected roles Super-Admin-only); `assign` is a retired alias and `assign_permissions` covers role contents only (`src/test/rbac/roleAssignmentPermissionKey.test.ts`) — so one key decides role assignment everywhere.
- The role editor's module tick-box follows `moduleSelection.ts`: it governs ordinary actions only, sensitive privileges are ticked one by one, clearing removes only that module — so a module tick never grants a sensitive privilege.
