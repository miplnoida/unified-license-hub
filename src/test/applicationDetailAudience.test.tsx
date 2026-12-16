import { describe, expect, it, vi } from 'vitest';
import { renderHook } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { applicationCanViewCurrentStep } from '@/lib/applicationViewMode';

const fixture = vi.hoisted(() => ({ role: 'pre_licensee', roleType: 'external', loading: false }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: { id: 'applicant', role: fixture.role } }) }));
vi.mock('@/hooks/useSecurityContext', () => ({ useSecurityContext: () => ({
  isLoading: fixture.loading,
  context: { authenticated: true, roles: [{ id: 'role', role_type: fixture.roleType }],
    permissions: [{ module: 'application_management', action: 'view' }] },
}) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { from: () => ({ select: () => ({ or: async () => ({ data: [] }) }) }) } }));

function audience() {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return renderHook(() => useUserDynamicPermissions(), {
    wrapper: ({ children }) => <QueryClientProvider client={client}>{children}</QueryClientProvider>,
  }).result.current;
}

describe('Application Detail audience with application view permission', () => {
  it.each(['pre_licensee', 'applicant', 'licensee_primary', 'licensee_secondary'])('%s stays external despite application access', role => {
    Object.assign(fixture, { role, roleType: 'external', loading: false });
    const access = audience();
    expect(access.hasModuleAccess('application_management')).toBe(true);
    expect(access.isInternal).toBe(false);
    expect(applicationCanViewCurrentStep(access.isInternal, true)).toBe(false);
  });
  it('preserves canonical internal staff even with an applicant legacy projection', () => {
    Object.assign(fixture, { role: 'applicant', roleType: 'internal', loading: false });
    const access = audience();
    expect(access.isInternal).toBe(true);
    expect(applicationCanViewCurrentStep(access.isInternal, true)).toBe(true);
  });
});