import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { supabase } from '@/integrations/supabase/client';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { nextStepForPasswordLink, type PasswordLinkResult } from '@/lib/passwordLinkOutcome';
import { toast } from 'sonner';
import { Lock, ShieldCheck, AlertTriangle, ArrowLeft, Eye, EyeOff } from 'lucide-react';
import { LandingNav } from '@/components/landing/LandingNav';

export default function ResetPassword() {
  const navigate = useNavigate();
  const [recoveryReady, setRecoveryReady] = useState(false);
  const [checking, setChecking] = useState(true);
  const [password, setPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [loading, setLoading] = useState(false);
  const [done, setDone] = useState(false);
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirm, setShowConfirm] = useState(false);

  useEffect(() => {
    const { data: { subscription } } = supabase.auth.onAuthStateChange((event, session) => {
      if (event === 'PASSWORD_RECOVERY' || (event === 'SIGNED_IN' && session)) {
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
      const query = new URLSearchParams(window.location.search);
      const hash = new URLSearchParams(window.location.hash.replace(/^#/, ''));
      const errorDescription = query.get('error_description') ?? hash.get('error_description');
      const code = query.get('code');
      const tokenHash = query.get('token_hash') ?? hash.get('token_hash');

      if (errorDescription) {
        console.warn('[ResetPassword] recovery link error:', errorDescription);
        setChecking(false);
        return;
      }

      if (code) {
        const { error } = await supabase.auth.exchangeCodeForSession(code);
        if (error) console.warn('[ResetPassword] code exchange failed:', error.message);
      } else if (tokenHash) {
        const { error } = await supabase.auth.verifyOtp({ type: 'recovery', token_hash: tokenHash });
        if (error) console.warn('[ResetPassword] token verification failed:', error.message);
      }

      const { data: { session } } = await supabase.auth.getSession();
      if (session) setRecoveryReady(true);
      setChecking(false);
    })();

    return () => subscription.unsubscribe();
  }, []);


  const handleReset = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!password || !confirm) {
      toast.error('Please fill all fields');
      return;
    }
    if (password.length < 8) {
      toast.error('Password must be at least 8 characters');
      return;
    }
    if (password !== confirm) {
      toast.error('Passwords do not match');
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
                  This password reset link is no longer valid. Please request a new one.
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-3">
                <Button className="w-full" onClick={() => navigate('/forgot-password')}>
                  Request New Link
                </Button>
                <Button variant="ghost" className="w-full" onClick={() => navigate('/')}>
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
                        type={showPassword ? 'text' : 'password'}
                        placeholder="Min. 8 characters"
                        className="pl-10 pr-10"
                        value={password}
                        onChange={(e) => setPassword(e.target.value)}
                        autoComplete="new-password"
                      />
                      <button type="button" onClick={() => setShowPassword(!showPassword)} className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground">
                        {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                      </button>
                    </div>
                  </div>
                  <div className="space-y-2">
                    <Label htmlFor="confirm-password">Confirm Password</Label>
                    <div className="relative">
                      <Lock className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
                      <Input
                        id="confirm-password"
                        type={showConfirm ? 'text' : 'password'}
                        placeholder="Confirm new password"
                        className="pl-10 pr-10"
                        value={confirm}
                        onChange={(e) => setConfirm(e.target.value)}
                        autoComplete="new-password"
                      />
                      <button type="button" onClick={() => setShowConfirm(!showConfirm)} className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground">
                        {showConfirm ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                      </button>
                    </div>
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
                <Button className="w-full" onClick={() => navigate('/')}>Sign In</Button>
              </CardContent>
            </>
          )}
        </Card>
      </div>
    </div>
  );
}
