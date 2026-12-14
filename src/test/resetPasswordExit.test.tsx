import { beforeEach, afterEach, describe, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import ResetPassword from '@/pages/ResetPassword';

const mocks = vi.hoisted(() => ({
  signOut: vi.fn(),
  exchange: vi.fn(),
  getSession: vi.fn(),
  replace: vi.fn(),
  errorToast: vi.fn(),
  invoke: vi.fn(),
}));
vi.mock('@/components/landing/LandingNav', () => ({ LandingNav: () => null }));
vi.mock('sonner', () => ({ toast: { error: mocks.errorToast, success: vi.fn() } }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { auth: {
  onAuthStateChange: vi.fn(() => ({ data: { subscription: { unsubscribe: vi.fn() } } })),
  getSession: mocks.getSession,
  exchangeCodeForSession: mocks.exchange,
  signOut: mocks.signOut,
}, functions: { invoke: mocks.invoke } } }));

beforeEach(() => {
  vi.clearAllMocks();
  vi.stubGlobal('location', { search: '?error=access_denied&error_description=Expired', hash: '', replace: mocks.replace });
  mocks.getSession.mockResolvedValue({ data: { session: null }, error: null });
  mocks.signOut.mockResolvedValue({ error: null });
});

describe('reset-password field validation', () => {
  beforeEach(() => {
    vi.stubGlobal('location', { search: '?code=valid-link', hash: '', replace: mocks.replace });
    mocks.exchange.mockResolvedValue({ error: null });
  });

  it.each(['        ', '                ', '\u00a0\u2003\u3000'])('rejects matching whitespace-only passwords before any reset call', async spaces => {
    render(<ResetPassword />);
    await screen.findByRole('button', { name: 'Update Password' });
    fireEvent.change(screen.getByLabelText('New Password', { exact: true }), { target: { value: spaces } });
    fireEvent.change(screen.getByLabelText('Confirm Password', { exact: true }), { target: { value: spaces } });
    fireEvent.click(screen.getByRole('button', { name: 'Update Password' }));
    expect(screen.getAllByText('Password cannot contain only spaces. Enter a password with non-space characters.')).toHaveLength(2);
    expect(screen.getByLabelText('New Password', { exact: true })).toHaveFocus();
    expect(screen.getByLabelText('Confirm Password', { exact: true })).toHaveAttribute('aria-invalid', 'true');
    expect(mocks.invoke).not.toHaveBeenCalled();
  });

  it('reports both blank required fields inline, focuses the first, and never sends a reset', async () => {
    render(<ResetPassword />);
    fireEvent.click(await screen.findByRole('button', { name: 'Update Password' }));
    const password = screen.getByLabelText('New Password', { exact: true });
    const confirm = screen.getByLabelText('Confirm Password', { exact: true });
    expect(password).toHaveAttribute('aria-invalid', 'true');
    expect(confirm).toHaveAttribute('aria-invalid', 'true');
    expect(password).toHaveAccessibleDescription('New Password is required.');
    expect(confirm).toHaveAccessibleDescription('Confirm Password is required.');
    expect(password).toHaveClass('border-destructive');
    expect(confirm).toHaveClass('border-destructive');
    expect(password).toHaveFocus();
    expect(mocks.errorToast).not.toHaveBeenCalled();
    expect(mocks.invoke).not.toHaveBeenCalled();
  });

  it.each(['New Password', 'Confirm Password'])('highlights only the blank %s field', async blank => {
    render(<ResetPassword />);
    await screen.findByRole('button', { name: 'Update Password' });
    const filled = blank === 'New Password' ? 'Confirm Password' : 'New Password';
    fireEvent.change(screen.getByLabelText(filled, { exact: true }), { target: { value: 'ValidPassword42!' } });
    fireEvent.click(screen.getByRole('button', { name: 'Update Password' }));
    expect(screen.getByLabelText(blank, { exact: true })).toHaveAttribute('aria-invalid', 'true');
    expect(screen.getByLabelText(blank, { exact: true })).toHaveFocus();
    expect(screen.queryByText(`${filled} is required.`)).toBeNull();
    expect(screen.getByLabelText(filled, { exact: true })).toHaveAttribute('aria-invalid', 'false');
    expect(mocks.invoke).not.toHaveBeenCalled();
  });

  it('clears the edited field independently without showing new validation while typing', async () => {
    render(<ResetPassword />);
    await screen.findByRole('button', { name: 'Update Password' });
    expect(screen.queryAllByRole('alert')).toHaveLength(0);
    fireEvent.click(screen.getByRole('button', { name: 'Update Password' }));
    fireEvent.change(screen.getByLabelText('New Password', { exact: true }), { target: { value: 'ValidPassword42!' } });
    expect(screen.queryByText('New Password is required.')).toBeNull();
    expect(screen.getByText('Confirm Password is required.')).toBeVisible();
    expect(screen.getByLabelText('New Password', { exact: true })).toHaveAttribute('aria-invalid', 'false');
  });

  it('keeps short-password and mismatch checks inline and blocks resetting', async () => {
    render(<ResetPassword />);
    await screen.findByRole('button', { name: 'Update Password' });
    fireEvent.change(screen.getByLabelText('New Password', { exact: true }), { target: { value: 'short' } });
    fireEvent.change(screen.getByLabelText('Confirm Password', { exact: true }), { target: { value: 'different' } });
    fireEvent.click(screen.getByRole('button', { name: 'Update Password' }));
    expect(screen.getByText('Password must be at least 8 characters')).toBeVisible();
    expect(screen.getByText('Passwords do not match')).toBeVisible();
    expect(mocks.errorToast).not.toHaveBeenCalled();
    expect(mocks.invoke).not.toHaveBeenCalled();
  });
});
afterEach(() => { cleanup(); vi.unstubAllGlobals(); });

describe('leaving a password-recovery link', () => {
  it('ends the recovery session before returning to /login, never the dashboard', async () => {
    let finish: (value: { error: null }) => void = () => {};
    mocks.signOut.mockImplementationOnce(() => new Promise(resolve => { finish = resolve; }));
    render(<ResetPassword />);
    fireEvent.click(await screen.findByRole('button', { name: 'Back to Sign In' }));
    expect(mocks.signOut).toHaveBeenCalledWith({ scope: 'local' });
    expect(mocks.replace).not.toHaveBeenCalled();
    finish({ error: null });
    await waitFor(() => expect(mocks.replace).toHaveBeenCalledExactlyOnceWith('/login'));
  });
  it('does not leave for sign-in while a session could not be cleared', async () => {
    mocks.signOut.mockResolvedValueOnce({ error: new Error('Offline') });
    render(<ResetPassword />);
    fireEvent.click(await screen.findByRole('button', { name: 'Back to Sign In' }));
    await waitFor(() => expect(mocks.errorToast).toHaveBeenCalled());
    expect(mocks.replace).not.toHaveBeenCalled();
  });
  it('refuses to navigate if a recovery session remains after sign-out', async () => {
    mocks.getSession.mockResolvedValueOnce({ data: { session: { user: { id: 'recovery-user' } } }, error: null });
    render(<ResetPassword />);
    fireEvent.click(await screen.findByRole('button', { name: 'Back to Sign In' }));
    await waitFor(() => expect(mocks.errorToast).toHaveBeenCalled());
    expect(mocks.replace).not.toHaveBeenCalled();
  });
  it('does not accept an old session when a newly opened code is invalid', async () => {
    vi.stubGlobal('location', { search: '?code=used-code', hash: '', replace: mocks.replace });
    mocks.exchange.mockResolvedValueOnce({ error: { message: 'Already used' } });
    render(<ResetPassword />);
    await screen.findByRole('button', { name: 'Back to Sign In' });
    expect(mocks.getSession).not.toHaveBeenCalled();
    expect(mocks.exchange).toHaveBeenCalledWith('used-code');
  });
  it('also clears the recovery session before requesting a replacement link', async () => {
    render(<ResetPassword />);
    fireEvent.click(await screen.findByRole('button', { name: 'Request New Link' }));
    await waitFor(() => expect(mocks.replace).toHaveBeenCalledExactlyOnceWith('/forgot-password'));
    expect(mocks.signOut).toHaveBeenCalledWith({ scope: 'local' });
  });
  it('shows the new-password form when a valid link was already read before this page loaded', async () => {
    const enc = (o: unknown) => btoa(JSON.stringify(o)).replace(/=+$/, '');
    const linkSession = { access_token: `${enc({ alg: 'HS256' })}.${enc({ amr: [{ method: 'otp', timestamp: 1 }] })}.sig` };
    vi.stubGlobal('location', { search: '', hash: '', replace: mocks.replace });
    mocks.getSession.mockResolvedValue({ data: { session: linkSession }, error: null });
    render(<ResetPassword />);
    expect(await screen.findByText('Set New Password')).toBeTruthy();
    expect(screen.queryByText('Invalid or Expired Link')).toBeNull();
  });
  it('does not offer a new password to an ordinary signed-in session with no link', async () => {
    const enc = (o: unknown) => btoa(JSON.stringify(o)).replace(/=+$/, '');
    const passwordSession = { access_token: `${enc({ alg: 'HS256' })}.${enc({ amr: [{ method: 'password', timestamp: 1 }] })}.sig` };
    vi.stubGlobal('location', { search: '', hash: '', replace: mocks.replace });
    mocks.getSession.mockResolvedValue({ data: { session: passwordSession }, error: null });
    render(<ResetPassword />);
    expect(await screen.findByText('Invalid or Expired Link')).toBeTruthy();
  });
});