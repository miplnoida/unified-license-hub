import { useEffect, useRef, useState } from 'react';
import { passwordWhitespaceError } from '@/lib/passwordWhitespace';
import { supabase } from '@/integrations/supabase/client';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { nextStepForPasswordLink, type PasswordLinkResult } from '@/lib/passwordLinkOutcome';
import { RESET_LINK_USED_OR_EXPIRED_MESSAGE } from '@/lib/passwordResetResend';
import { isEmailedLinkSession, leavePasswordRecovery } from '@/lib/passwordRecoveryExit';
import { toast } from 'sonner';
import { Lock, ShieldCheck, AlertTriangle, ArrowLeft, Eye, EyeOff } from 'lucide-react';
import { LandingNav } from '@/components/landing/LandingNav';

export default function ResetPassword() {
  const [recoveryReady, setRecoveryReady] = useState(false);
  const [checking, setChecking] = useState(true);
  const [password, setPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [loading, setLoading] = useState(false);
  const [done, setDone] = useState(false);
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirm, setShowConfirm] = useState(false);
  const [leaving, setLeaving] = useState(false);
  const [errors, setErrors] = useState<{ password?: string; confirm?: string }>({});
  const passwordInput = useRef<HTMLInputElement>(null);
  const confirmInput = useRef<HTMLInputElement>(null);

  useEffect(() => {
    const query = new URLSearchParams(window.location.search);
    const hash = new URLSearchParams(window.location.hash.replace(/^#/, ''));
    const linkHasError = Boolean(query.get('error') || hash.get('error') || query.get('error_description') || hash.get('error_description'));
    const { data: { subscription } } = supabase.auth.onAuthStateChange((event, session) => {
      if (!linkHasError && event === 'PASSWORD_RECOVERY' && session) {
        setRecoveryReady(true);
        setChecking(false);
      }
    });

    // Recovery links reach this page in three shapes depending on the auth flow:
    //  1. implicit  — tokens in the URL hash (handled automatically by the client)
    //  2. PKCE      — `?code=...`
    //  3. verify    — `?token_hash=...&type=recovery`
    // Establish the recovery session explicitly for (2) and (3), and surface
    // provider errors instead of silently showing "invalid link".
    (async () => {
      const errorDescription = query.get('error_description') ?? hash.get('error_description');
      const code = query.get('code');
      const tokenHash = query.get('token_hash') ?? hash.get('token_hash');

      if (linkHasError) {
        console.warn('[ResetPassword] recovery link error:', errorDescription);
        setChecking(false);
        return;
      }

      if (code) {
        const { error } = await supabase.auth.exchangeCodeForSession(code);
        if (error) console.warn('[ResetPassword] code exchange failed:', error.message);
        setRecoveryReady(!error);
      } else if (tokenHash) {
        const { error } = await supabase.auth.verifyOtp({ type: 'recovery', token_hash: tokenHash });
        if (error) console.warn('[ResetPassword] token verification failed:', error.message);
        setRecoveryReady(!error);
      } else {
        // The sign-in client reads the link and clears it from the address as the app starts,
        // which can happen before this page loads. A stored reset-link session is then the
        // only sign that a valid link was opened, so do not report it as invalid.
        const { data: { session } } = await supabase.auth.getSession();
        if (session && (hash.get('type') === 'recovery' || isEmailedLinkSession(session))) setRecoveryReady(true);
      }
      setChecking(false);
    })();

    return () => subscription.unsubscribe();
  }, []);

  const leaveRecovery = async (destination: '/login' | '/forgot-password') => {
    setLeaving(true);
    try {
      await leavePasswordRecovery(destination);
    } catch {
      setLeaving(false);
      toast.error('Unable to end the password-reset session. Please try again.');
    }
  };

  const handleReset = async (e: React.FormEvent) => {
    e.preventDefault();
    const nextErrors: typeof errors = {};
    if (!password) nextErrors.password = 'New Password is required.';
    else if (passwordWhitespaceError(password)) nextErrors.password = passwordWhitespaceError(password);
    else if (password.length < 8) nextErrors.password = 'Password must be at least 8 characters';
    if (!confirm) nextErrors.confirm = 'Confirm Password is required.';
    else if (passwordWhitespaceError(confirm)) nextErrors.confirm = passwordWhitespaceError(confirm);
    else if (password && password !== confirm) nextErrors.confirm = 'Passwords do not match';
    setErrors(nextErrors);
    if (nextErrors.password || nextErrors.confirm) {
      (nextErrors.password ? passwordInput : confirmInput).current?.focus();
      return;
    }
    setLoading(true);
    // The server route sets the password as this person and clears any "must change password"
    // requirement, so a password set from a one-time link is final.
    let result: PasswordLinkResult = null;
    try {
      const { data, error } = await supabase.functions.invoke('complete-password-change', { body: { new_password: password } });
      result = (data as PasswordLinkResult) ?? null;
      if (error) {
        const ctx = (error as { context?: { json?: () => Promise<unknown> } }).context;
        try { result = ((await ctx?.json?.()) as PasswordLinkResult) ?? null; } catch { result = null; }
      }
    } catch { result = null; }
    const next = nextStepForPasswordLink(result);
    if (next.kind === 'stop') {
      setLoading(false);
      toast.error(next.message);
      return;
    }
    if (next.kind === 'direct_route') {
      // Accounts without a staff or institution profile (applicants) use the direct route.
      const { error } = await supabase.auth.updateUser({ password });
      if (error) {
        setLoading(false);
        toast.error(error.message);
        return;
      }
    }
    // A password set from a verified reset link ends any temporary sign-in lock on this
    // account; the server decides whether this session qualifies.
    try { await supabase.rpc('auth_lockout_clear_after_reset'); } catch { /* the lock ends on its own */ }
    setLoading(false);
    setPassword('');
    setConfirm('');
    await supabase.auth.signOut();
    setDone(true);
    toast.success('Password updated successfully. Please sign in.');
  };

  return (
    <div className="min-h-screen flex flex-col bg-background">
      <LandingNav />
      <div className="flex-1 flex items-center justify-center p-4">
        <Card className="w-full max-w-md">
          {checking && (
            <CardHeader className="text-center">
              <CardTitle>Verifying recovery link…</CardTitle>
            </CardHeader>
          )}

          {!checking && !recoveryReady && !done && (
            <>
              <CardHeader className="text-center space-y-2">
                <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-destructive/10">
                  <AlertTriangle className="h-7 w-7 text-destructive" />
                </div>
                <CardTitle className="text-2xl font-bold">Invalid or Expired Link</CardTitle>
                <CardDescription>
                  {RESET_LINK_USED_OR_EXPIRED_MESSAGE}
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-3">
                <Button className="w-full" disabled={leaving} onClick={() => void leaveRecovery('/forgot-password')}>
                  Request New Link
                </Button>
                <Button variant="ghost" className="w-full" disabled={leaving} onClick={() => void leaveRecovery('/login')}>
                  <ArrowLeft className="mr-2 h-4 w-4" /> Back to Sign In
                </Button>
              </CardContent>
            </>
          )}

          {!checking && recoveryReady && !done && (
            <>
              <CardHeader className="text-center space-y-2">
                <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-primary/10">
                  <Lock className="h-7 w-7 text-primary" />
                </div>
                <CardTitle className="text-2xl font-bold">Set New Password</CardTitle>
                <CardDescription>Enter a new password for your account.</CardDescription>
              </CardHeader>
              <CardContent>
                <form onSubmit={handleReset} className="space-y-4">
                  <div className="space-y-2">
                    <Label htmlFor="new-password">New Password</Label>
                    <div className="relative">
                      <Lock className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
                      <Input
                        id="new-password"
                        ref={passwordInput}
                        aria-required="true"
                        aria-invalid={Boolean(errors.password)}
                        aria-describedby={errors.password ? 'new-password-error' : undefined}
                        type={showPassword ? 'text' : 'password'}
                        placeholder="Min. 8 characters"
                        className={`pl-10 pr-10 ${errors.password ? 'border-destructive focus-visible:ring-destructive' : ''}`}
                        value={password}
                        onChange={(e) => {
                          setPassword(e.target.value);
                          setErrors(current => ({ ...current, password: undefined }));
                        }}
                        autoComplete="new-password"
                      />
                      <button type="button" onClick={() => setShowPassword(!showPassword)} className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground">
                        {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                      </button>
                    </div>
                    {errors.password && <p id="new-password-error" className="text-sm text-destructive" role="alert">{errors.password}</p>}
                  </div>
                  <div className="space-y-2">
                    <Label htmlFor="confirm-password">Confirm Password</Label>
                    <div className="relative">
                      <Lock className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
                      <Input
                        id="confirm-password"
                        ref={confirmInput}
                        aria-required="true"
                        aria-invalid={Boolean(errors.confirm)}
                        aria-describedby={errors.confirm ? 'confirm-password-error' : undefined}
                        type={showConfirm ? 'text' : 'password'}
                        placeholder="Confirm new password"
                        className={`pl-10 pr-10 ${errors.confirm ? 'border-destructive focus-visible:ring-destructive' : ''}`}
                        value={confirm}
                        onChange={(e) => {
                          setConfirm(e.target.value);
                          setErrors(current => ({ ...current, confirm: undefined }));
                        }}
                        autoComplete="new-password"
                      />
                      <button type="button" onClick={() => setShowConfirm(!showConfirm)} className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground">
                        {showConfirm ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                      </button>
                    </div>
                    {errors.confirm && <p id="confirm-password-error" className="text-sm text-destructive" role="alert">{errors.confirm}</p>}
                  </div>
                  <Button type="submit" className="w-full" disabled={loading}>
                    {loading ? 'Updating...' : 'Update Password'}
                  </Button>
                </form>
              </CardContent>
            </>
          )}

          {done && (
            <>
              <CardHeader className="text-center space-y-2">
                <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-primary/10">
                  <ShieldCheck className="h-7 w-7 text-primary" />
                </div>
                <CardTitle>Password Updated</CardTitle>
                <CardDescription>
                  Your password has been changed. Please sign in with your new password.
                </CardDescription>
              </CardHeader>
              <CardContent>
                <Button className="w-full" disabled={leaving} onClick={() => void leaveRecovery('/login')}>Sign In</Button>
              </CardContent>
            </>
          )}
        </Card>
      </div>
    </div>
  );
}
