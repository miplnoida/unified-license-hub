import { beforeEach, describe, expect, it, vi } from 'vitest';
const mocks = vi.hoisted(() => ({ signOut: vi.fn(), getSession: vi.fn() }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { auth: mocks } }));
import { endPasswordRecoverySession } from '@/lib/passwordRecoveryExit';
beforeEach(() => vi.clearAllMocks());
describe('password recovery session completion', () => {
  it('ends only the current recovery session and verifies it is gone', async () => {
    mocks.signOut.mockResolvedValue({ error: null });
    mocks.getSession.mockResolvedValue({ data: { session: null }, error: null });
    await endPasswordRecoverySession();
    expect(mocks.signOut).toHaveBeenCalledWith({ scope: 'local' });
  });
  it('does not report success when sign-out fails', async () => {
    mocks.signOut.mockResolvedValue({ error: new Error('unavailable') });
    await expect(endPasswordRecoverySession()).rejects.toThrow('unavailable');
    expect(mocks.getSession).not.toHaveBeenCalled();
  });
  it('does not report success when the session remains active', async () => {
    mocks.signOut.mockResolvedValue({ error: null });
    mocks.getSession.mockResolvedValue({ data: { session: { access_token: 'test' } }, error: null });
    await expect(endPasswordRecoverySession()).rejects.toThrow('still active');
  });
});