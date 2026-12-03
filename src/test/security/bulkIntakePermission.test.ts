import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

// Owner rule (DEF-E4-57): bulk intake uses the dedicated Application Management "Import"
// permission on both the service and the screen, never the complaint permission.
const service = readFileSync(resolve(__dirname, '../../../supabase/functions/bulk-intake/index.ts'), 'utf8');
const screen = readFileSync(resolve(__dirname, '../../pages/admin/BulkIntake.tsx'), 'utf8');

describe('Bulk intake permission', () => {
  it('the service requires Application Management Import', () => {
    expect(service).toMatch(/requireUserPermission\(req,\s*"application_management",\s*"import"\)/);
  });
  it('the service no longer accepts the complaint permission', () => {
    expect(service).not.toMatch(/requireUserPermission\(req,\s*"complaint_management"/);
  });
  it('every screen action is hidden without Import', () => {
    const gated = screen.match(/<PermissionGate[\s\S]*?module="application_management"[\s\S]*?action="import"/g) ?? [];
    expect(gated.length).toBe(2);
    expect(screen.match(/<Button data-rbac="application_management\.import"/g)?.length).toBe(3);
  });
});
