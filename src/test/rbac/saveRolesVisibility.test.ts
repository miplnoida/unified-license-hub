/**
 * Role assignment in Employee Management is authorised only by role_management.assign_role,
 * the same key the server command enforces. The Save Roles button must be really hidden
 * (PermissionGate), not just labelled, and the row action must follow the same permission.
 */
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const source = readFileSync(resolve(process.cwd(), 'src/pages/admin/UserManagement.tsx'), 'utf8');

describe('Employee Management: role assignment visibility', () => {
  it('wraps Save Roles in a permission gate for role_management.assign_role', () => {
    const gate = /<PermissionGate module="role_management" action="assign_role">([\s\S]*?)<\/PermissionGate>/.exec(source);
    expect(gate).not.toBeNull();
    expect(gate![1]).toContain('Save Roles');
    expect(source.split('Save Roles').length - 1).toBe(1);
  });

  it('offers the Edit roles row action only to holders of the same permission', () => {
    expect(source).toContain("hasPermission('role_management', 'assign_role')");
    expect(source).toMatch(/canAssignRoles \? \[\{ label: 'Edit roles'/);
    expect(source).not.toMatch(/^\s*\{ label: 'Edit roles'/m);
  });
});
