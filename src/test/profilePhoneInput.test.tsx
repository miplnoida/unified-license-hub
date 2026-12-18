import { beforeEach, describe, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';

const state = vi.hoisted(() => ({ phone: '', update: vi.fn(), refresh: vi.fn() }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: {
  id: 'profile-test', fullName: 'Profile User', email: 'profile@qa.olras.invalid',
  role: 'pre_licensee', isPreLicensee: true,
}, refreshUser: state.refresh }) }));
vi.mock('@/contexts/PpocContext', () => ({ usePpoc: () => ({ isPpoc: false, mappedLicensees: [] }) }));
vi.mock('@/hooks/useNotificationPreferenceAccess', () => ({ useNotificationPreferenceAccess: () => false }));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => <div>{children}</div> }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { auth: { getSession: async () => ({ data: { session: null } }) }, from: () => {
  let saving = false;
  const builder: any = {
    select: () => builder, eq: () => builder,
    update: (value: unknown) => { saving = true; state.update(value); return builder; },
    maybeSingle: async () => ({ data: saving ? { id: 'profile-test' } : { full_name: 'Profile User', phone: state.phone }, error: null }),
  };
  return builder;
} } }));

import Profile from '@/pages/Profile';

describe('Profile phone input', () => {
  beforeEach(() => { cleanup(); state.phone = ''; state.update.mockClear(); state.refresh.mockClear(); });

  it('rejects letters and special characters when typing while preserving leading zeros', async () => {
    render(<Profile />);
    const phone = screen.getByRole('textbox', { name: 'Phone Number' });
    await userEvent.type(phone, '001abc+-(664) 123!');
    expect(phone).toHaveValue('001664123');
    await userEvent.click(screen.getByRole('button', { name: 'Save Changes' }));
    expect(state.update).toHaveBeenCalledWith(expect.objectContaining({ phone: '001664123' }));
  });

  it('filters pasted mixed text and allows clearing the optional phone', async () => {
    const user = userEvent.setup();
    render(<Profile />);
    const phone = screen.getByRole('textbox', { name: 'Phone Number' });
    fireEvent.change(phone, { target: { value: 'abc+1 (664)-123#45' } });
    expect(phone).toHaveValue('166412345');
    await user.clear(phone);
    await user.click(screen.getByRole('button', { name: 'Save Changes' }));
    expect(state.update).toHaveBeenCalledWith(expect.objectContaining({ phone: null }));
  });

  it('blocks saving a previously stored invalid phone until corrected', async () => {
    state.phone = '123abc!';
    render(<Profile />);
    const phone = screen.getByRole('textbox', { name: 'Phone Number' });
    await waitFor(() => expect(phone).toHaveValue('123abc!'));
    await userEvent.click(screen.getByRole('button', { name: 'Save Changes' }));
    expect(screen.getByText('Phone number must contain digits only.')).toBeInTheDocument();
    expect(state.update).not.toHaveBeenCalled();
    await userEvent.clear(phone);
    await userEvent.type(phone, '123456');
    expect(screen.queryByText('Phone number must contain digits only.')).not.toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Save Changes' }));
    expect(state.update).toHaveBeenCalledWith(expect.objectContaining({ phone: '123456' }));
  });
});