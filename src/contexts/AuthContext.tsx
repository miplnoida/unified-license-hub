import { forgetPrivateSearches } from '@/hooks/usePrivateSearch';
import React, { createContext, useContext, useState, useCallback, useEffect, useRef, ReactNode } from 'react';
import { watchRemoteSession } from '@/lib/remoteSessionGuard';
import { isEmailedLinkSession } from '@/lib/passwordRecoveryExit';
import { supabase } from '@/integrations/supabase/client';
import { Session } from '@supabase/supabase-js';
import { PlatformUser } from '@/types/platform';
import { fetchPlatformUser } from '@/lib/authHelpers';
import { DEACTIVATED_NOTICE, isDeactivatedAccount } from '@/lib/accountActiveGate';
import { toast } from 'sonner';

/** Read as the app starts, before the sign-in client clears the emailed link from the address. */
const LANDED_ON_PASSWORD_LINK = typeof window !== 'undefined' && /(^|[#&])type=recovery(&|$)/.test(window.location.hash);

/** A password link that lands on any other page (links issued without a return page) goes to the password page. */
function sendLinkLandingToPasswordPage() {
  if (window.location.pathname !== '/reset-password') window.location.replace('/reset-password');
}

/**
 * Auth gateway failures (e.g. HTTP 504 with a plain-text body) surface from the
 * client library as an empty/structural message such as "{}". Never show that
 * to users; show a safe human-readable fallback instead.
 */
export function safeAuthErrorMessage(message: string | undefined, status?: number): string {
  const m = (message ?? '').trim();
  const meaningless = !m || /^[{}[\]\s]*$/.test(m) || m === 'null' || m === 'undefined';
  if (meaningless || (status !== undefined && status >= 500)) {
    return 'Sign-in could not be completed. Please try again.';
  }
  // The sign-in service reports a deactivated account as "User is banned"; say it plainly.
  if (/user is banned/i.test(m)) return DEACTIVATED_NOTICE;
  return m;
}
import { logLogin, logLogout } from '@/lib/complianceAudit';
import { registrationBinding } from '@/lib/registrationBinding';
import { secureSignIn, signInRefusalMessage, SIGN_IN_UNAVAILABLE } from '@/lib/secureSignIn';

export type MfaStatus = 'not_required' | 'pending' | 'verified';

interface AuthContextType {
  user: PlatformUser | null;
  session: Session | null;
  /** True while session or profile is still being determined */
  loading: boolean;
  /** True when a valid session exists (even if profile is still loading) */
  isAuthenticated: boolean;
  mfaStatus: MfaStatus;
  requires2FA: boolean;
  isFullyAuthenticated: boolean;
  refreshUser: () => Promise<void>;
  mark2FAVerified: (userId: string) => Promise<boolean>;
  clear2FAState: () => void;
  login: (email: string, password: string, captchaVerificationId?: string | null) => Promise<{ error?: string; requires2FA?: boolean; needsChallenge?: boolean }>;
  signup: (email: string, password: string, fullName: string, role?: string) => Promise<{ error?: string }>;
  logout: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<PlatformUser | null>(null);
  const [session, setSession] = useState<Session | null>(null);
  const [loading, setLoading] = useState(true);
  const [mfaStatus, setMfaStatus] = useState<MfaStatus>('not_required');
  const liveSession = useRef<Session | null>(null);

  const clear2FAState = useCallback(() => {
    try {
      sessionStorage.removeItem('pending_2fa_user_id');
      sessionStorage.removeItem('two_factor_verified_user_id');
    } catch {
      /* ignore */
    }
    setMfaStatus('not_required');
  }, []);

  // The server decides whether this session has passed the second sign-in
  // check; nothing stored in the browser counts as proof. Any failure to get a
  // positive answer leaves the session pending.
  const readSecondFactor = useCallback(async (): Promise<boolean | null> => {
    try {
      const { data, error } = await supabase.rpc('second_factor_satisfied');
      if (error) return null;
      return data === true;
    } catch {
      return null;
    }
  }, []);

  const mark2FAVerified = useCallback(async (_userId: string): Promise<boolean> => {
    const satisfied = (await readSecondFactor()) === true;
    try {
      sessionStorage.removeItem('pending_2fa_user_id');
    } catch {
      /* ignore */
    }
    setMfaStatus(satisfied ? 'verified' : 'pending');
    if (satisfied) {
      // The profile could not be read before the check was passed: load it now.
      try {
        const { data } = await supabase.auth.getSession();
        const sess = data.session;
        if (sess?.user) {
          const platformUser = await fetchPlatformUser(sess.user.id, sess.user.email || '');
          setUser(platformUser);
        }
      } catch (err) {
        console.error('[Auth] Failed to load profile after the sign-in check:', err);
      }
    }
    return satisfied;
  }, [readSecondFactor]);

  const loadUser = useCallback(async (sess: Session) => {
    try {
      // Ask the server first. A definite "not passed" means this account needs
      // the second sign-in check and the server refuses every other request for
      // this session, so the profile cannot be read yet: show the code step with
      // the identity from the sign-in itself and load the profile afterwards.
      const gateAnswer = await readSecondFactor();
      if (liveSession.current?.access_token !== sess.access_token) return;
      if (gateAnswer === false) {
        setUser((prev) => prev && prev.id === sess.user.id ? prev : {
          id: sess.user.id,
          email: sess.user.email || '',
          fullName: sess.user.email || '',
          role: 'applicant',
          status: 'active',
          isPreLicensee: false,
          forcePasswordChange: false,
          twoFactorEnabled: true,
        } as PlatformUser);
        try {
          sessionStorage.setItem('pending_2fa_user_id', sess.user.id);
        } catch {
          /* ignore */
        }
        setMfaStatus('pending');
        return;
      }
      const platformUser = await fetchPlatformUser(sess.user.id, sess.user.email || '');
      if (liveSession.current?.access_token !== sess.access_token) return;
      if (isDeactivatedAccount(platformUser)) {
        // Deactivated while signed in: end this session now instead of letting
        // it run until the sign-in token expires.
        toast.error(DEACTIVATED_NOTICE);
        clear2FAState();
        await supabase.auth.signOut().catch(() => {});
        setUser(null);
        setSession(null);
        return;
      }
      setUser(platformUser);
      if (platformUser.twoFactorEnabled) {
        // Already confirmed above for this same session: do not ask twice.
        const satisfied = gateAnswer === true ? true : await readSecondFactor();
        if (liveSession.current?.access_token !== sess.access_token) return;
        if (satisfied === null) {
          // The server could not be asked (for example a dropped connection).
          // A session it already confirmed stays as it is; anything else waits.
          setMfaStatus((prev) => (prev === 'verified' ? 'verified' : 'pending'));
        } else if (satisfied) {
          setMfaStatus('verified');
          try {
            sessionStorage.removeItem('pending_2fa_user_id');
          } catch {
            /* ignore */
          }
        } else {
          try {
            sessionStorage.setItem('pending_2fa_user_id', sess.user.id);
          } catch {
            /* ignore */
          }
          setMfaStatus('pending');
        }
      } else {
        try {
          sessionStorage.removeItem('pending_2fa_user_id');
        } catch {
          /* ignore */
        }
        setMfaStatus('not_required');
      }
    } catch (err) {
      console.error('[Auth] Failed to hydrate user profile:', err);
      // Do NOT call setUser(null) here. Clearing user on a transient network
      // error would trigger the !user guard in ProtectedRoute, unmounting the
      // current page and destroying any open dialogs / in-progress form state.
      // The existing user object remains valid — only clear it on explicit logout.
    }
  }, [readSecondFactor, clear2FAState]);

  // Opening a page announces the session twice at almost the same moment; both share one load.
  const loadInProgress = useRef<{ token: string; done: Promise<void> } | null>(null);
  const hydrateUser = useCallback((sess: Session): Promise<void> => {
    if (loadInProgress.current?.token === sess.access_token) return loadInProgress.current.done;
    const done = loadUser(sess).finally(() => {
      if (loadInProgress.current?.done === done) loadInProgress.current = null;
    });
    loadInProgress.current = { token: sess.access_token, done };
    return done;
  }, [loadUser]);

  const refreshUser = useCallback(async () => {
    if (!session) return;
    // A change was just saved: wait for any earlier load, then read again.
    await loadInProgress.current?.done.catch(() => {});
    await hydrateUser(session);
  }, [hydrateUser, session]);

  useEffect(() => {
    // onAuthStateChange fires for EVERY Supabase auth event — including
    // TOKEN_REFRESHED and SIGNED_IN triggered by Supabase's own visibility
    // listener when the browser tab regains focus. If we call setLoading(true)
    // here, the route guard renders <AuthLoadingScreen />, which unmounts the
    // current page and destroys all open dialogs and in-progress form state.
    //
    // Fix: onAuthStateChange NEVER controls the loading gate. It only silently
    // updates session/user in the background. The loading gate is set once on
    // mount and cleared only after the initial getSession() resolves.
    const { data: { subscription } } = supabase.auth.onAuthStateChange(
      async (event, incoming) => {
        // A session opened by an emailed reset link is never a portal sign-in.
        const newSession = isEmailedLinkSession(incoming) ? null : incoming;
        liveSession.current = newSession;
        if (incoming && !newSession && event === 'PASSWORD_RECOVERY') sendLinkLandingToPasswordPage();
        setSession(newSession);
        if (newSession) {
          // Defer hydration to avoid Supabase client deadlock
          setTimeout(() => {
            hydrateUser(newSession).catch(err =>
              console.warn('[Auth] background re-hydration failed:', err)
            );
          }, 0);
        } else {
          // Genuine sign-out — clear user so route guard redirects to login
          setUser(null);
          clear2FAState();
        }
      }
    );

    // Initial session check — the ONLY place that lowers the loading gate.
    // After this resolves, loading stays false forever; tab switches, token
    // refreshes, and session revalidations all happen silently.
    supabase.auth.getSession().then(({ data: { session: existing } }) => {
      if (existing && isEmailedLinkSession(existing) && LANDED_ON_PASSWORD_LINK) sendLinkLandingToPasswordPage();
      if (existing && !isEmailedLinkSession(existing)) {
        liveSession.current = existing;
        setSession(existing);
        hydrateUser(existing).finally(() => setLoading(false));
      } else {
        setLoading(false);
      }
    });

    return () => subscription.unsubscribe();
  }, [hydrateUser]);

  // Other-device sign-out is not broadcast between browsers. Revalidate with
  // Auth while visible and on return, rather than waiting for token expiry.
  useEffect(() => {
    if (!session) return;
    return watchRemoteSession({
      validate: () => supabase.auth.getUser(),
      revoked: async () => {
        liveSession.current = null;
        setSession(null);
        setUser(null);
        clear2FAState();
        toast.info('Your session has ended. Please sign in again.');
        // Clear this browser only; never revoke other newly-created sessions.
        await supabase.auth.signOut({ scope: 'local' }).catch(() => {});
      },
    });
  }, [session, clear2FAState]);

  // Re-hydrate every 5 minutes so delegated permissions begin/end automatically
  // without requiring a logout/login round-trip.
  useEffect(() => {
    if (!session) return;
    const interval = setInterval(() => {
      hydrateUser(session).catch(err =>
        console.warn('[Auth] Periodic re-hydrate failed:', err)
      );
    }, 5 * 60 * 1000);
    return () => clearInterval(interval);
  }, [session, hydrateUser]);

  // When user is set after initial load, mark loading as done
  useEffect(() => {
    if (user && loading) setLoading(false);
  }, [user, loading]);

  const login = useCallback(async (email: string, password: string, captchaVerificationId?: string | null) => {
    // The server sign-in step checks the password, counts wrong attempts, enforces the
    // temporary lock and writes the security log entry itself.
    const result = await secureSignIn(email, password, false, captchaVerificationId);
    if (result.ok === false) {
      return { error: signInRefusalMessage(result, safeAuthErrorMessage), needsChallenge: result.code === 'challenge_required' };
    }
    if (!result.access_token || !result.refresh_token) return { error: SIGN_IN_UNAVAILABLE };
    const { data, error } = await supabase.auth.setSession({
      access_token: result.access_token, refresh_token: result.refresh_token,
    });
    if (error) {
      const status = (error as { status?: number }).status;
      return { error: safeAuthErrorMessage(error.message, status) };
    }
    const authUserId = data.user?.id;
    if (!authUserId) return { requires2FA: false };

    // Fire-and-forget audit of successful login.
    logLogin(email).catch(() => {});

    const [{ data: profile }, { data: preProfile }] = await Promise.all([
      supabase.from('profiles').select('two_factor_enabled').eq('id', authUserId).maybeSingle(),
      supabase.from('pre_license_users').select('two_factor_enabled').eq('id', authUserId).maybeSingle(),
    ]);
    const enabled = Boolean(
      (profile as { two_factor_enabled?: boolean } | null)?.two_factor_enabled ||
      (preProfile as { two_factor_enabled?: boolean } | null)?.two_factor_enabled
    );
    return { requires2FA: enabled };
  }, []);

  const signup = useCallback(async (email: string, password: string, fullName: string, role?: string) => {
    // The server creates the account only for an address verified by code in this browser.
    void role;
    const { data, error } = await supabase.functions.invoke('create-applicant-account', {
      body: { email, password, full_name: fullName, client_binding: registrationBinding() },
    });
    if (error || !data?.ok) return { error: String(data?.error ?? 'The account could not be created. Please try again.') };
    const signedIn = await login(email, password);
    return signedIn.error ? { error: signedIn.error } : {};
  }, [login]);

  const logout = useCallback(async () => {
    forgetPrivateSearches();
    // Log BEFORE signOut so auth.uid() is still available server-side.
    const currentUserId = session?.user?.id;
    if (currentUserId) {
      await logLogout(currentUserId).catch(() => {});
    }
    // End the server record of this session's second sign-in check while the
    // session still exists; sign-out continues even if this fails.
    try {
      await supabase.rpc('second_factor_revoke_current');
    } catch {
      /* ignore */
    }
    clear2FAState();
    try {
      Object.keys(sessionStorage)
        .filter((k) => k.startsWith('registration_approval_cache:'))
        .forEach((k) => sessionStorage.removeItem(k));
    } catch {
      /* ignore */
    }
    await supabase.auth.signOut();
    liveSession.current = null;
    setUser(null);
    setSession(null);
  }, [clear2FAState, session]);


  const requires2FA = !!session && !!user?.twoFactorEnabled;
  const isFullyAuthenticated = !!session && (mfaStatus === 'not_required' || mfaStatus === 'verified');

  return (
    <AuthContext.Provider
      value={{
        user,
        session,
        isAuthenticated: !!session,
        mfaStatus,
        requires2FA,
        isFullyAuthenticated,
        refreshUser,
        mark2FAVerified,
        clear2FAState,
        loading,
        login,
        signup,
        logout,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (!context) {
    // Defensive fallback: avoid crashing the entire app if a component is
    // rendered outside the provider (e.g. during HMR module desync). Returns
    // a "loading, unauthenticated" stub so guards safely render a skeleton
    // rather than blanking the whole app.
    console.warn('[useAuth] called outside AuthProvider — returning safe stub');
    return {
      user: null,
      session: null,
      loading: true,
      isAuthenticated: false,
      mfaStatus: 'not_required',
      requires2FA: false,
      isFullyAuthenticated: false,
      mark2FAVerified: async () => false,
      clear2FAState: () => {},
      refreshUser: async () => {},
      login: async () => ({ error: 'Auth not ready' }),
      signup: async () => ({ error: 'Auth not ready' }),
      logout: async () => {},
    } as AuthContextType;
  }
  return context;
}
