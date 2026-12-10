import { useEffect, useState } from 'react';
import { registrationBinding } from '@/lib/registrationBinding';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Mail, CheckCircle2, Loader2, RefreshCw } from 'lucide-react';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import type { RegistrationFormData } from '@/hooks/useRegistrationForm';
import { markEmailVerifiedLocally } from '@/lib/registrationEmailVerified';
import { isValidEmailFormat } from '@/lib/registrationFieldLimits';
import type { VerificationCodeStage } from '@/lib/registrationEmailVerification';

interface Props {
  form: RegistrationFormData;
  errors: Record<string, string>;
  setField: (field: string, value: string | boolean) => void;
  /** Resolved verification email from parent (covers static + dynamic schemas). */
  verificationEmail?: string;
  onVerified?: () => void;
  /** Lets the enclosing Next/Continue action distinguish a missing code from an unrequested OTP. */
  onCodeSentChange?: (sent: boolean, stage?: VerificationCodeStage) => void;
}

/**
 * Reusable registration email OTP block. Rendered at whichever registration
 * step the admin configured (see `registrationEmailVerification.ts`). This is
 * the only place the registration OTP flow is implemented.
 */
export function EmailVerificationSection({ form, errors, setField, verificationEmail, onVerified, onCodeSentChange }: Props) {
  // Resolved email: prefer parent-provided value (covers dynamic schemas), fall back to form.email.
  const resolvedEmail = (verificationEmail || form.email || '').trim().toLowerCase();
  const emailValid = isValidEmailFormat(resolvedEmail);
  const [otpSending, setOtpSending] = useState(false);
  const [otpSent, setOtpSent] = useState(false);
  const [sentToEmail, setSentToEmail] = useState<string>('');
  const [otpCode, setOtpCode] = useState('');
  const [otpVerifying, setOtpVerifying] = useState(false);
  /** The refusal for the code currently in the box; cleared when the code is edited. */
  const [codeRefusal, setCodeRefusal] = useState('');
  const [cooldown, setCooldown] = useState(0);

  useEffect(() => {
    const stage: VerificationCodeStage = !otpSent ? 'none' : codeRefusal ? 'rejected' : otpCode ? 'entered' : 'sent';
    onCodeSentChange?.(otpSent, stage);
    return () => onCodeSentChange?.(false, 'none');
  }, [otpSent, otpCode, codeRefusal, onCodeSentChange]);

  // Marker/server restore + email-change reset now live in the page-level hook
  // (`useEmailVerificationStatus`) so the verified flag survives later steps and
  // page refreshes, not only while this block is mounted.

  // If the user changes the email after sending an OTP, reset OTP-sent state.
  if (otpSent && sentToEmail && resolvedEmail !== sentToEmail) {
    queueMicrotask(() => {
      setOtpSent(false);
      setOtpCode('');
      setCodeRefusal('');
      setSentToEmail('');
    });
  }

  const startCooldown = () => {
    setCooldown(60);
    const interval = setInterval(() => {
      setCooldown((prev) => {
        if (prev <= 1) {
          clearInterval(interval);
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
  };

  const handleSendOtp = async () => {
    // One click === one send: block re-entry while a send is in flight.
    if (otpSending) return;
    if (!resolvedEmail) {
      toast.error('Please provide an email address first');
      return;
    }
    if (!emailValid) {
      toast.error('The email address looks invalid. Please correct it before verifying.');
      return;
    }
    setOtpSending(true);
    try {
      const { data, error } = await supabase.functions.invoke('send-registration-otp', {
        body: { email: resolvedEmail, channel: 'email', client_binding: registrationBinding() },
      });
      if (error) { toast.error('Failed to send verification code'); return; }
      if (data?.error) { toast.error(data.error); return; }
      setOtpSent(true);
      setCodeRefusal('');
      setSentToEmail(resolvedEmail);
      startCooldown();
      toast.success('Verification code sent to ' + resolvedEmail);
    } catch {
      toast.error('Failed to send verification code');
    } finally {
      setOtpSending(false);
    }
  };

  const handleVerifyOtp = async () => {
    if (otpVerifying) return;
    if (!otpCode || otpCode.length !== 6) {
      toast.error('Please enter the 6-digit code');
      return;
    }
    setOtpVerifying(true);
    try {
      const { data, error } = await supabase.functions.invoke('verify-registration-otp', {
        body: { email: resolvedEmail, code: otpCode, channel: 'email', client_binding: registrationBinding() },
      });
      if (error) { toast.error('Verification failed'); return; }
      if (data?.error) { setCodeRefusal(String(data.error)); toast.error(data.error); return; }
      if (data?.verified) {
        setCodeRefusal('');
        markEmailVerifiedLocally(resolvedEmail);
        setField('emailVerified', true);
        onVerified?.();
        toast.success('Email verified successfully!');
      }
    } catch {
      toast.error('Verification failed');
    } finally {
      setOtpVerifying(false);
    }
  };

  return (
    <div className="form-section">
      <h3 className="text-lg font-semibold text-foreground">Email Verification</h3>
      <p className="text-sm text-muted-foreground">
        {form.emailVerified
          ? 'Your email address has been successfully verified.'
          : 'Verify your email address to proceed with registration.'}
      </p>

      {form.emailVerified ? (
        <div className="flex items-center gap-3 mt-4 p-4 rounded-lg bg-green-50 border border-green-200 dark:bg-green-950/30 dark:border-green-800">
          <CheckCircle2 className="h-5 w-5 text-green-600" />
          <div>
            <p className="font-medium text-green-800 dark:text-green-400">Email Verified</p>
            <p className="text-sm text-green-600 dark:text-green-500">{resolvedEmail || form.email}</p>
          </div>
        </div>
      ) : (
        <div className="mt-4 space-y-4">
          <div className="flex items-center gap-2 text-sm text-muted-foreground">
            <Mail className="h-4 w-4" />
            <span>
              Verification will be sent to:{' '}
              <strong className="text-foreground">{resolvedEmail || '(no email provided)'}</strong>
            </span>
          </div>

          {!otpSent ? (
            <Button type="button" variant="outline" onClick={handleSendOtp} disabled={otpSending || !resolvedEmail || !emailValid || cooldown > 0}>
              {otpSending ? <Loader2 className="h-4 w-4 mr-2 animate-spin" /> : <Mail className="h-4 w-4 mr-2" />}
              Send Verification Code
            </Button>
          ) : (
            <div className="space-y-3">
              <p className="text-sm text-muted-foreground">
                We sent a 6-digit code to{' '}
                <strong className="text-foreground">{sentToEmail || resolvedEmail}</strong>. It expires in
                10 minutes. If this address is not correct, correct the email address and request a new code.
              </p>

              <div className="flex gap-2 max-w-sm">
                <Input
                  placeholder="Enter 6-digit code"
                  value={otpCode}
                  onChange={(e) => { setOtpCode(e.target.value.replace(/\D/g, '').slice(0, 6)); setCodeRefusal(''); }}
                  maxLength={6}
                  aria-label="Verification code"
                  aria-invalid={codeRefusal ? true : undefined}
                  aria-describedby={codeRefusal ? 'verification-code-error' : undefined}
                  className={`font-mono text-center tracking-widest text-lg${codeRefusal ? ' border-destructive' : ''}`}
                />
                <Button type="button" onClick={handleVerifyOtp} disabled={otpVerifying || otpCode.length !== 6}>
                  {otpVerifying ? <Loader2 className="h-4 w-4 animate-spin" /> : 'Verify'}
                </Button>
              </div>
              {codeRefusal && (
                <p id="verification-code-error" role="alert" className="text-sm text-destructive">{codeRefusal}</p>
              )}
              <Button data-rbac="registration_management.create" type="button" variant="ghost" size="sm" onClick={handleSendOtp} disabled={cooldown > 0 || otpSending}>
                <RefreshCw className="h-3 w-3 mr-1" />
                {cooldown > 0 ? `Resend in ${cooldown}s` : 'Resend Code'}
              </Button>
            </div>
          )}
          {errors.emailVerified && <p className="text-sm text-destructive">{errors.emailVerified}</p>}
        </div>
      )}
    </div>
  );
}
