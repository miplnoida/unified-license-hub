import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import ChangePassword from '@/pages/ChangePassword';
import Profile from '@/pages/Profile';
const mocks = vi.hoisted(() => ({ error: vi.fn(), invoke: vi.fn(), update: vi.fn(), signIn: vi.fn() }));
vi.mock('sonner', () => ({ toast: { error: mocks.error, success: vi.fn() } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: { id: 'qa-user', fullName: 'Password Check', email: 'password-check@qa.olras.invalid', isPreLicensee: true, forcePasswordChange: true }, loading: false, refreshUser: vi.fn() }) }));
vi.mock('@/contexts/PpocContext', () => ({ usePpoc: () => ({ isPpoc: false, mappedLicensees: [] }) }));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => children }));
vi.mock('@/components/shared/PageHeader', () => ({ PageHeader: () => null }));
vi.mock('@/pages/profile/NotificationPreferences', () => ({ default: () => null }));
vi.mock('@/hooks/useNotificationPreferenceAccess', () => ({ useNotificationPreferenceAccess: () => false }));
vi.mock('@/integrations/supabase/client', () => {
  const query: any = { select: () => query, eq: () => query, maybeSingle: async () => ({ data: null, error: null }) };
  return { supabase: { from: () => query, functions: { invoke: mocks.invoke }, auth: { updateUser: mocks.update, signInWithPassword: mocks.signIn, getSession: async () => ({ data: { session: null } }) } } };
});
beforeEach(() => vi.clearAllMocks());
afterEach(cleanup);
function renderPasswordPage(page: React.ReactNode) {
  return render(<QueryClientProvider client={new QueryClient({ defaultOptions: { queries: { retry: false } } })}><MemoryRouter>{page}</MemoryRouter></QueryClientProvider>);
}
describe('other password-update entry points', () => {
  it.each(['change', 'profile'])('rejects matching spaces on %s before sending any password', async page => {
    renderPasswordPage(page === 'change' ? <ChangePassword /> : <Profile />);
    if (page === 'profile') {
      fireEvent.mouseDown(screen.getByRole('tab', { name: /^Change Password$/ }), { button: 0, ctrlKey: false });
      await screen.findByRole('button', { name: /^Update Password$/ });
      fireEvent.change(screen.getByLabelText('Current Password'), { target: { value: 'CurrentPassword42!' } });
    }
    if (page === 'change') fireEvent.change(screen.getByLabelText('Current Password'), { target: { value: 'CurrentPassword42!' } });
    fireEvent.change(screen.getByLabelText('New Password'), { target: { value: '        ' } });
    fireEvent.change(screen.getByLabelText('Confirm New Password'), { target: { value: '        ' } });
    fireEvent.click(screen.getByRole('button', { name: /^Update Password$/ }));
    expect(screen.getAllByText('Password cannot contain only spaces. Enter a password with non-space characters.')).toHaveLength(2);
    expect(mocks.invoke).not.toHaveBeenCalled();
    expect(mocks.signIn).not.toHaveBeenCalled();
    expect(mocks.update).not.toHaveBeenCalled();
  });
  it('shows both required fields on forced Change Password without a toast or update', () => {
    render(<MemoryRouter><ChangePassword /></MemoryRouter>);
    fireEvent.click(screen.getByRole('button', { name: /^Update Password$/ }));
    expect(screen.getByLabelText('New Password')).toHaveAccessibleDescription('New Password is required.');
    expect(screen.getByLabelText('Confirm New Password')).toHaveAccessibleDescription('Confirm Password is required.');
    expect(screen.getByLabelText('Current Password')).toHaveAccessibleDescription('Current Password is required.');
    expect(screen.getByLabelText('Current Password')).toHaveFocus();
    expect(screen.getByLabelText('Confirm New Password')).toHaveClass('border-destructive');
    expect(mocks.error).not.toHaveBeenCalled();
    expect(mocks.invoke).not.toHaveBeenCalled();
  });
  it('shows all three blank fields in Profile and blocks reauthentication and update', async () => {
    renderPasswordPage(<Profile />);
    fireEvent.mouseDown(screen.getByRole('tab', { name: /^Change Password$/ }), { button: 0, ctrlKey: false });
    fireEvent.click(await screen.findByRole('button', { name: /^Update Password$/ }));
    expect(screen.getByLabelText('Current Password')).toHaveAccessibleDescription('Current Password is required.');
    expect(screen.getByLabelText('New Password')).toHaveAccessibleDescription('New Password is required.');
    expect(screen.getByLabelText('Confirm New Password')).toHaveAccessibleDescription('Confirm Password is required.');
    expect(screen.getByLabelText('Current Password')).toHaveFocus();
    expect(mocks.error).not.toHaveBeenCalled();
    expect(mocks.signIn).not.toHaveBeenCalled();
    expect(mocks.update).not.toHaveBeenCalled();
  });
});
