import React from 'react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { render } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const state = vi.hoisted(() => ({ role: 'analyst', modules: [] as string[], bypass: false, perms: [] as string[] }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({
  user: { id: 'test-user', role: state.role }, session: { user: { id: 'test-user' } },
  loading: false, isFullyAuthenticated: true, mfaStatus: 'not_required',
}) }));
vi.mock('@/hooks/usePermissions', () => ({ useUserDynamicPermissions: () => ({
  hasPermission: (m: string, a: string) => state.bypass || state.perms.includes(`${m}.${a}`),
  hasModuleAccess: (m: string) => state.bypass || state.modules.includes(m),
  isBypassRole: state.bypass, enforceDynamic: !state.bypass, isLoading: false, isInternal: true,
}) }));
vi.mock('@/contexts/PpocContext', () => ({ usePpoc: () => ({ isPpoc: false, loading: false }) }));
vi.mock('@/components/shared/AccessDenied', () => ({ AccessDenied: () => <div>access-notice</div> }));
vi.mock('@/components/shared/AuthLoadingScreen', () => ({ AuthLoadingScreen: () => null }));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: { children: React.ReactNode }) => children }));

import { PortalRoute } from '@/components/auth/PortalRoute';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { APPLICATIONS_STAFF_MODULES, PAYMENTS_STAFF_MODULES } from '@/lib/staffSharedPageAccess';

function open(staffModules?: string[]) {
  const Page = vi.fn(() => null);
  const view = render(<MemoryRouter><PortalRoute area="licensing" capability="can_view_status" staffModules={staffModules}><Page /></PortalRoute></MemoryRouter>);
  return { Page, view };
}

describe('DEF-E4-28: shared Applications and Payments pages follow the staff remit', () => {
  beforeEach(() => { state.role = 'analyst'; state.modules = []; state.bypass = false; state.perms = []; });

  it('refuses staff whose role covers neither applications nor licensing', () => {
    state.modules = ['role_management', 'user_management', 'settings'];
    const { Page, view } = open(APPLICATIONS_STAFF_MODULES);
    expect(Page).not.toHaveBeenCalled();
    expect(view.getByText('access-notice')).toBeTruthy();
  });

  it('refuses Payments for staff without applications or fees', () => {
    state.modules = ['role_management'];
    expect(open(PAYMENTS_STAFF_MODULES).Page).not.toHaveBeenCalled();
  });

  it('opens Applications for staff with the applications module', () => {
    state.modules = ['application_management'];
    expect(open(APPLICATIONS_STAFF_MODULES).Page).toHaveBeenCalled();
  });

  it('opens Payments for staff with the fees module', () => {
    state.modules = ['fee_management'];
    expect(open(PAYMENTS_STAFF_MODULES).Page).toHaveBeenCalled();
  });

  it('always opens for a Super Administrator', () => {
    state.role = 'super_admin'; state.bypass = true;
    expect(open(APPLICATIONS_STAFF_MODULES).Page).toHaveBeenCalled();
  });

  it('leaves institution users unaffected', () => {
    state.role = 'licensee_primary';
    expect(open(APPLICATIONS_STAFF_MODULES).Page).toHaveBeenCalled();
  });

  it('leaves other shared pages unchanged for staff', () => {
    expect(open(undefined).Page).toHaveBeenCalled();
  });
});

describe('DEF-E4-29: settings change controls need the edit permission', () => {
  beforeEach(() => { state.bypass = false; state.perms = []; });

  it('hides a change control from a view-only role and shows it with edit', () => {
    state.perms = ['settings.view'];
    const hidden = render(<PermissionGate module="settings" action="edit"><button>Save Changes</button></PermissionGate>);
    expect(hidden.queryByText('Save Changes')).toBeNull();
    hidden.unmount();
    state.perms = ['settings.view', 'settings.edit'];
    const shown = render(<PermissionGate module="settings" action="edit"><button>Save Changes</button></PermissionGate>);
    expect(shown.getByText('Save Changes')).toBeTruthy();
  });

  it.each([
    'src/pages/settings/BrandingSettings.tsx',
    'src/pages/settings/SecuritySettings.tsx',
    'src/pages/admin/MasterDataManagement.tsx',
  ])('every marked change button in %s sits inside a permission gate', (file) => {
    const source = readFileSync(resolve(process.cwd(), file), 'utf8');
    const marked = source.match(/<Button data-rbac="settings\.(edit|export)"/g) ?? [];
    const gated = source.match(/<PermissionGate module="settings" action="(edit|export)"><Button data-rbac="settings\.(edit|export)"/g) ?? [];
    expect(marked.length).toBeGreaterThan(0);
    expect(gated.length).toBe(marked.length);
  });
});
