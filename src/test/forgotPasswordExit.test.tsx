import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import ForgotPassword from '@/pages/ForgotPassword';

const mocks = vi.hoisted(() => ({ signOut: vi.fn(), getSession: vi.fn(), reset: vi.fn(), replace: vi.fn(), error: vi.fn() }));
vi.mock('@/components/landing/LandingNav', () => ({ LandingNav: () => null }));
vi.mock('sonner', () => ({ toast: { error: mocks.error, success: vi.fn(), info: vi.fn() } }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { auth: {
  signOut: mocks.signOut, getSession: mocks.getSession, resetPasswordForEmail: mocks.reset,
} } }));

beforeEach(() => {
  vi.clearAllMocks();
  vi.stubGlobal('location', { replace: mocks.replace });
  mocks.signOut.mockResolvedValue({ error: null });
  mocks.getSession.mockResolvedValue({ data: { session: null }, error: null });
  mocks.reset.mockResolvedValue({ error: null });
});
afterEach(() => { cleanup(); vi.unstubAllGlobals(); });

describe('Forgot Password return to sign-in', () => {
  it('ends any recovery session and returns to /login, not Home', async () => {
    render(<ForgotPassword />);
    fireEvent.click(screen.getByRole('button', { name: 'Back to Sign In' }));
    await waitFor(() => expect(mocks.replace).toHaveBeenCalledExactlyOnceWith('/login'));
    expect(mocks.signOut).toHaveBeenCalledWith({ scope: 'local' });
  });
  it('returns from the sent-link screen to /login after clearing the session', async () => {
    render(<ForgotPassword />);
    fireEvent.change(screen.getByLabelText('Email'), { target: { value: 'recovery-check@qa.olras.invalid' } });
    fireEvent.click(screen.getByRole('button', { name: 'Send Reset Link' }));
    await screen.findByText('Check Your Inbox');
    fireEvent.click(screen.getByRole('button', { name: 'Back to Sign In' }));
    await waitFor(() => expect(mocks.replace).toHaveBeenCalledExactlyOnceWith('/login'));
  });
  it('stays on the current screen when sign-out fails', async () => {
    mocks.signOut.mockResolvedValueOnce({ error: new Error('Offline') });
    render(<ForgotPassword />);
    fireEvent.click(screen.getByRole('button', { name: 'Back to Sign In' }));
    await waitFor(() => expect(mocks.error).toHaveBeenCalled());
    expect(mocks.replace).not.toHaveBeenCalled();
  });
});