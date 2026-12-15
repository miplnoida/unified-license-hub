import { afterEach, describe, expect, it, vi } from 'vitest';
import { isRevokedSessionError, watchRemoteSession, REMOTE_SESSION_CHECK_MS } from '@/lib/remoteSessionGuard';

afterEach(() => { vi.useRealTimers(); vi.restoreAllMocks(); });
describe('other-device revocation', () => {
  it('recognizes only definite session failures, not outages', () => {
    expect(isRevokedSessionError({ code: 'session_not_found' })).toBe(true);
    expect(isRevokedSessionError({ code: 'refresh_token_not_found' })).toBe(true);
    expect(isRevokedSessionError({ name: 'AuthSessionMissingError' })).toBe(true);
    expect(isRevokedSessionError({ code: 'unexpected_failure' })).toBe(false);
    expect(isRevokedSessionError(null)).toBe(false);
  });
  it('ends a revoked device on its next check and leaves a valid device alone', async () => {
    vi.useFakeTimers();
    vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('visible');
    const validate = vi.fn().mockResolvedValue({ error: null });
    const revoked = vi.fn();
    const stop = watchRemoteSession({ validate, revoked });
    await vi.advanceTimersByTimeAsync(0);
    expect(revoked).not.toHaveBeenCalled();
    validate.mockResolvedValue({ error: { code: 'session_not_found' } });
    await vi.advanceTimersByTimeAsync(REMOTE_SESSION_CHECK_MS);
    expect(revoked).toHaveBeenCalledTimes(1);
    stop();
  });
  it('checks on focus, preserves sessions on network failure, and cleans up', async () => {
    vi.useFakeTimers();
    vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('visible');
    const validate = vi.fn().mockRejectedValue(new Error('offline'));
    const revoked = vi.fn();
    const stop = watchRemoteSession({ validate, revoked });
    await vi.advanceTimersByTimeAsync(0);
    window.dispatchEvent(new Event('focus'));
    await vi.advanceTimersByTimeAsync(0);
    expect(validate).toHaveBeenCalledTimes(2);
    expect(revoked).not.toHaveBeenCalled();
    stop();
    window.dispatchEvent(new Event('focus'));
    await vi.advanceTimersByTimeAsync(REMOTE_SESSION_CHECK_MS);
    expect(validate).toHaveBeenCalledTimes(2);
  });
  it('ignores a response belonging to a disposed session', async () => {
    let resolve!: (value: { error: { code: string } }) => void;
    vi.spyOn(document, 'visibilityState', 'get').mockReturnValue('visible');
    const revoked = vi.fn();
    const stop = watchRemoteSession({ validate: () => new Promise(r => { resolve = r; }), revoked });
    stop();
    resolve({ error: { code: 'session_not_found' } });
    await Promise.resolve();
    expect(revoked).not.toHaveBeenCalled();
  });
});