/** Only definite authentication failures end a session; outages never do. */
export function isRevokedSessionError(error: { code?: string; name?: string } | null | undefined): boolean {
  return !!error && (error.name === 'AuthSessionMissingError' || [
    'session_not_found', 'session_expired', 'refresh_token_not_found', 'refresh_token_already_used',
    'bad_jwt', 'user_not_found',
  ].includes(error.code || ''));
}

export const REMOTE_SESSION_CHECK_MS = 15_000;

/** Server validation, not cached getSession; skip overlap and ignore stale responses. */
export function watchRemoteSession(options: {
  validate: () => Promise<{ error: { code?: string; name?: string } | null }>;
  revoked: () => void | Promise<void>;
}) {
  let stopped = false;
  let checking = false;
  const check = async () => {
    if (stopped || checking || document.visibilityState === 'hidden') return;
    checking = true;
    try {
      const { error } = await options.validate();
      if (!stopped && isRevokedSessionError(error)) {
        stopped = true;
        await options.revoked();
      }
    } catch {
      // Network failures are not evidence of revocation.
    } finally {
      checking = false;
    }
  };
  const interval = window.setInterval(check, REMOTE_SESSION_CHECK_MS);
  window.addEventListener('focus', check);
  document.addEventListener('visibilitychange', check);
  void check();
  return () => {
    stopped = true;
    window.clearInterval(interval);
    window.removeEventListener('focus', check);
    document.removeEventListener('visibilitychange', check);
  };
}