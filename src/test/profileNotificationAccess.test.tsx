import { beforeEach, describe, expect, it, vi } from 'vitest';
import { cleanup, render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { MemoryRouter } from 'react-router-dom';

const state = vi.hoisted(() => ({
  role: 'pre_licensee', isInternal: false, isLoading: false, permitted: false,
  permission: vi.fn(), matrix: vi.fn(),
}));
vi.mock('@/hooks/usePermissions', () => ({ useUserDynamicPermissions: () => ({
  isInternal: state.isInternal, isLoading: state.isLoading,
  hasPermission: (...args: unknown[]) => { state.permission(...args); return state.permitted; },
}) }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: {
  id: 'profile-test', fullName: 'Profile User', email: 'profile@qa.olras.invalid',
  role: state.role, isPreLicensee: state.role === 'pre_licensee',
} }) }));
vi.mock('@/contexts/PpocContext', () => ({ usePpoc: () => ({ isPpoc: false, mappedLicensees: [] }) }));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => <div>{children}</div> }));
vi.mock('@/components/notifications/NotificationPreferenceMatrix', () => ({ NotificationPreferenceMatrix: () => {
  state.matrix(); return <div>Preference controls</div>;
} }));
vi.mock('@/integrations/supabase/client', () => {
  const builder: any = {
    select: () => builder, eq: () => builder,
    maybeSingle: async () => ({ data: null, error: null }),
    then: (resolve: any) => Promise.resolve({ data: [], error: null }).then(resolve),
  };
  return { supabase: { from: () => builder, auth: { getSession: async () => ({ data: { session: null } }) } } };
});

import Profile from '@/pages/Profile';
import NotificationPreferences from '@/pages/profile/NotificationPreferences';
import NotificationSettings from '@/pages/settings/NotificationSettings';

describe('Profile notification audience', () => {
  beforeEach(() => {
    cleanup();
    Object.assign(state, { role: 'pre_licensee', isInternal: false, isLoading: false, permitted: false });
    state.permission.mockClear(); state.matrix.mockClear();
  });

  it.each(['applicant', 'pre_licensee', 'licensee_primary', 'licensee_secondary'])('hides preferences for %s even with a notification permission', async role => {
    state.role = role; state.permitted = true;
    render(<Profile />);
    expect(screen.getByRole('tab', { name: 'Profile Details' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('tab', { name: 'Change Password' }));
    expect(screen.getByRole('button', { name: 'Update Password' })).toBeInTheDocument();
    expect(screen.queryByRole('tab', { name: 'Notifications' })).not.toBeInTheDocument();
    expect(state.matrix).not.toHaveBeenCalled();
  });

  it.each(['super_admin', 'admin', 'licensing_officer'])('retains preferences for authorised %s', async role => {
    Object.assign(state, { role, isInternal: true, permitted: true });
    render(<Profile />);
    await userEvent.click(screen.getByRole('tab', { name: 'Notifications' }));
    expect(screen.getByText('Preference controls')).toBeInTheDocument();
    expect(state.permission).toHaveBeenCalledWith('notification_management', 'view');
  });

  it('hides the tab from internal staff without viewing authority', () => {
    Object.assign(state, { role: 'admin', isInternal: true });
    render(<Profile />);
    expect(screen.queryByRole('tab', { name: 'Notifications' })).not.toBeInTheDocument();
  });

  it('does not flash the tab while permissions load', () => {
    Object.assign(state, { role: 'admin', isInternal: true, permitted: true, isLoading: true });
    render(<Profile />);
    expect(screen.queryByRole('tab', { name: 'Notifications' })).not.toBeInTheDocument();
  });

  it('does not mount preferences through either alternative entry point for an applicant', () => {
    render(<MemoryRouter><NotificationPreferences /><NotificationSettings /></MemoryRouter>);
    expect(screen.queryByText('Preference controls')).not.toBeInTheDocument();
    expect(state.matrix).not.toHaveBeenCalled();
  });
});