import { useEffect, useState } from 'react';
import { supabase } from '@/integrations/supabase/client';
import { leavePasswordRecovery } from '@/lib/passwordRecoveryExit';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { toast } from 'sonner';
import { Mail, ArrowLeft, MailCheck } from 'lucide-react';
import { LandingNav } from '@/components/landing/LandingNav';
import {
  RESET_LINK_RESEND_WAIT_SECONDS,
  RESET_LINK_SINGLE_USE_NOTE,
  resetLinkThrottleSeconds,
  resetLinkWaitMessage,
} from '@/lib/passwordResetResend';

type Step = 'email' | 'sent';

export default function ForgotPassword() {
  const [step, setStep] = useState<Step>('email');
  const [email, setEmail] = useState('');
  const [loading, setLoading] = useState(false);
  const [leaving, setLeaving] = useState(false);
  // Seconds until another link may be requested; applies to every address alike.
  const [waitSeconds, setWaitSeconds] = useState(0);

  useEffect(() => {
    if (waitSeconds <= 0) return;
    const timer = window.setTimeout(() => setWaitSeconds((s) => Math.max(s - 1, 0)), 1000);
    return () => window.clearTimeout(timer);
  }, [waitSeconds]);

  const sendResetLink = async (target: string) => {
    return supabase.auth.resetPasswordForEmail(target, {
      redirectTo: `${window.location.origin}/reset-password`,
    });
  };

  const handleSend = async (e: React.FormEvent) => {
    e.preventDefault();
    const target = email.trim().toLowerCase();
    if (!target) {
      toast.error('Please enter your email');
      return;
    }
    setLoading(true);
    const { error } = await sendResetLink(target);
    setLoading(false);
    const throttled = resetLinkThrottleSeconds(error);
    if (throttled !== null) {
      // A link was requested moments ago: no new one was sent, so do not say it was.
      setWaitSeconds(throttled);
      toast.info(resetLinkWaitMessage(throttled));
      setStep('sent');
      return;
    }
    if (error) {
      // Do not reveal whether email exists; only show generic transport errors.
      console.warn('[ForgotPassword] resetPasswordForEmail error:', error.message);
    }
    setWaitSeconds(RESET_LINK_RESEND_WAIT_SECONDS);
    toast.success('If the account exists, a reset link has been sent.');
    setStep('sent');
  };

  const handleResend = async () => {
    const target = email.trim().toLowerCase();
    if (!target || waitSeconds > 0) return;
    setLoading(true);
    const { error } = await sendResetLink(target);
    setLoading(false);
    const throttled = resetLinkThrottleSeconds(error);
    if (throttled !== null) {
      setWaitSeconds(throttled);
      toast.info(resetLinkWaitMessage(throttled));
      return;
    }
    if (error) console.warn('[ForgotPassword] resetPasswordForEmail error:', error.message);
    setWaitSeconds(RESET_LINK_RESEND_WAIT_SECONDS);
    toast.success('If the account exists, a new reset link has been sent.');
  };

  const backToSignIn = async () => {
    setLeaving(true);
    try {
      await leavePasswordRecovery('/login');
    } catch {
      setLeaving(false);
      toast.error('Unable to end the password-reset session. Please try again.');
    }
  };

  return (
    <div className="min-h-screen flex flex-col bg-background">
      <LandingNav />
      <div className="flex-1 flex items-center justify-center p-4">
        <Card className="w-full max-w-md">
          {step === 'email' && (
            <>
              <CardHeader className="text-center space-y-2">
                <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-primary/10">
                  <Mail className="h-7 w-7 text-primary" />
                </div>
                <CardTitle className="text-2xl font-bold">Forgot Password</CardTitle>
                <CardDescription>
                  Enter your email and we'll send you a secure password reset link.
                </CardDescription>
              </CardHeader>
              <CardContent>
                <form onSubmit={handleSend} className="space-y-4">
                  <div className="space-y-2">
                    <Label htmlFor="reset-email">Email</Label>
                    <div className="relative">
                      <Mail className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
                      <Input
                        id="reset-email"
                        type="email"
                        placeholder="your.email@example.com"
                        className="pl-10"
                        value={email}
                        onChange={(e) => setEmail(e.target.value)}
                        autoComplete="email"
                      />
                    </div>
                  </div>
                  <Button type="submit" className="w-full" disabled={loading}>
                    {loading ? 'Sending...' : 'Send Reset Link'}
                  </Button>
                  <Button variant="ghost" className="w-full" type="button" disabled={leaving} onClick={() => void backToSignIn()}>
                    <ArrowLeft className="mr-2 h-4 w-4" /> Back to Sign In
                  </Button>
                </form>
              </CardContent>
            </>
          )}

          {step === 'sent' && (
            <>
              <CardHeader className="text-center space-y-2">
                <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-primary/10">
                  <MailCheck className="h-7 w-7 text-primary" />
                </div>
                <CardTitle className="text-2xl font-bold">Check Your Inbox</CardTitle>
                <CardDescription>
                  If an account exists for <span className="font-medium text-foreground">{email}</span>,
                  we've sent a password reset link. Follow the link to create a new password.
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-3">
                <p className="text-center text-sm text-muted-foreground">{RESET_LINK_SINGLE_USE_NOTE}</p>
                <Button
                  variant="outline"
                  className="w-full"
                  type="button"
                  disabled={loading || waitSeconds > 0}
                  onClick={handleResend}
                >
                  {loading
                    ? 'Sending...'
                    : waitSeconds > 0
                      ? `Resend Reset Link in ${waitSeconds}s`
                      : 'Resend Reset Link'}
                </Button>
                <Button variant="ghost" className="w-full" type="button" disabled={leaving} onClick={() => void backToSignIn()}>
                  <ArrowLeft className="mr-2 h-4 w-4" /> Back to Sign In
                </Button>
              </CardContent>
            </>
          )}
        </Card>
      </div>
    </div>
  );
}
