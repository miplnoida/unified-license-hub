import { Input } from '@/components/ui/input';
import { personNameInputAllowed } from '@/lib/personName';
import { PasswordInput } from '@/components/ui/password-input';
import { Label } from '@/components/ui/label';
import { Lock, CheckCircle2, XCircle, Loader2, Mail, Phone, User } from 'lucide-react';
import { useState, useEffect, useMemo } from 'react';
import { supabase } from '@/integrations/supabase/client';
import type { RegistrationFormData } from '@/hooks/useRegistrationForm';

interface Props {
  form: RegistrationFormData;
  errors: Record<string, string>;
  setField: (field: string, value: string | boolean) => void;
  updateMode?: boolean;
}

import { PASSWORD_RULES } from '@/lib/registrationCredentials';
import { CountryTelephoneInput } from './CountryTelephoneInput';
import { isValidEmailFormat } from '@/lib/registrationFieldLimits';

export function PrimaryUserStep({ form, errors, setField, updateMode = false }: Props) {
  const [usernameStatus, setUsernameStatus] = useState<'idle' | 'checking' | 'available' | 'taken'>('idle');
  const [emailStatus, setEmailStatus] = useState<'idle' | 'checking' | 'available' | 'taken'>('idle');

  useEffect(() => {
    const v = form.email.trim().toLowerCase();
    if (updateMode || !v || !isValidEmailFormat(v)) {
      setEmailStatus('idle');
      return;
    }
    setEmailStatus('checking');
    const timer = setTimeout(async () => {
      try {
        const { data, error } = await supabase.rpc('check_primary_user_email_exists' as any, { p_email: v });
        if (error) { setEmailStatus('idle'); return; }
        setEmailStatus(data === true ? 'taken' : 'available');
      } catch {
        setEmailStatus('idle');
      }
    }, 500);
    return () => clearTimeout(timer);
  }, [form.email, updateMode]);

  useEffect(() => {
    if (updateMode || !form.username.trim() || form.username.trim().length < 3) {
      setUsernameStatus('idle');
      return;
    }
    const timer = setTimeout(async () => {
      setUsernameStatus('checking');
      try {
        const { data } = await supabase
          .from('registrations' as never)
          .select('id')
          .eq('username', form.username.trim())
          .limit(1);
        setUsernameStatus(data && data.length > 0 ? 'taken' : 'available');
      } catch {
        setUsernameStatus('idle');
      }
    }, 500);
    return () => clearTimeout(timer);
  }, [form.username, updateMode]);

  const emailValid = form.email ? isValidEmailFormat(form.email) : null;
  const emailError = errors.email || (emailValid === false ? 'Enter a valid email address, for example name@example.com' : undefined);
  const passwordsMatch = form.confirmPassword ? form.password === form.confirmPassword : null;

  const passwordChecks = useMemo(() => {
    if (!form.password) return null;
    return PASSWORD_RULES.map(rule => ({
      ...rule,
      passed: rule.test(form.password),
    }));
  }, [form.password]);

  const allPasswordRulesPassed = passwordChecks?.every(r => r.passed) ?? false;

  return (
    <div className="space-y-6">
      <div className="form-section">
        <h3 className="text-lg font-semibold text-foreground">Contact Information</h3>
        <p className="text-sm text-muted-foreground">Details of the primary contact person for this application.</p>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-4 md:gap-6 pt-2">
          <div className="space-y-2">
            <Label htmlFor="firstName">First Name <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
            <Input
              id="firstName"
              maxLength={75}
              value={form.firstName}
              onChange={e => { if (personNameInputAllowed({ type: 'text', label: 'First name' }, e.target.value, form.firstName)) setField('firstName', e.target.value); }}
              placeholder="Enter first name"
              className={errors.firstName ? 'border-destructive' : ''}
            />
            {errors.firstName && <p className="text-sm text-destructive">{errors.firstName}</p>}
          </div>
          <div className="space-y-2">
            <Label htmlFor="lastName">Last Name <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
            <Input
              id="lastName"
              maxLength={75}
              value={form.lastName}
              onChange={e => { if (personNameInputAllowed({ type: 'text', label: 'Last name' }, e.target.value, form.lastName)) setField('lastName', e.target.value); }}
              placeholder="Enter last name"
              className={errors.lastName ? 'border-destructive' : ''}
            />
            {errors.lastName && <p className="text-sm text-destructive">{errors.lastName}</p>}
          </div>

          <div className="space-y-2">
            <Label htmlFor="telephone">Telephone <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
              <CountryTelephoneInput
                label="Telephone"
                country={form.telephone__phone_country}
                onCountryChange={code => setField('telephone__phone_country', code)}
                value={form.telephone}
                onChange={value => setField('telephone', value)}
                onBlur={() => undefined}
                invalid={!!errors.telephone}
              />
            {errors.telephone && <p className="text-sm text-destructive">{errors.telephone}</p>}
          </div>

          <div className="space-y-2">
            <Label htmlFor="email">Email <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
            <div className="relative">
              <Mail className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
              <Input
                id="email"
                maxLength={100}
                type="email"
                value={form.email}
                onChange={e => setField('email', e.target.value)}
                placeholder="name@company.com"
                aria-invalid={!!emailError}
                aria-describedby={emailError ? 'primary-email-error' : undefined}
                className={`pl-10 ${emailError ? 'border-destructive' : ''}`}
              />
              <div className="absolute right-3 top-1/2 -translate-y-1/2">
                {emailStatus === 'checking' && <Loader2 className="h-4 w-4 animate-spin text-muted-foreground" />}
                {emailStatus !== 'checking' && emailValid !== null && (
                  emailValid && emailStatus !== 'taken'
                    ? <CheckCircle2 className="h-4 w-4 text-green-600" />
                    : <XCircle className="h-4 w-4 text-destructive" />
                )}
              </div>
            </div>
            {emailError && <p id="primary-email-error" className="text-sm text-destructive">{emailError}</p>}
            {!emailError && emailStatus === 'taken' && (
              <p className="text-sm text-destructive">This email is already registered</p>
            )}
            {!emailError && emailStatus === 'available' && (
              <p className="text-sm text-green-600">Email is available</p>
            )}
          </div>
        </div>
      </div>

      {/* Username */}
      <div className="form-section">
        <h3 className="text-lg font-semibold text-foreground">Account Details</h3>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4 md:gap-6 pt-2">
          <div className="space-y-2">
            <Label htmlFor="username">Username</Label>
            <div className="relative">
              <User className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
              <Input
                id="username"
                maxLength={50}
                value={form.username}
                onChange={e => setField('username', e.target.value.toLowerCase().replace(/[^a-z0-9_]/g, ''))}
                placeholder="Choose a username (optional)"
                className="pl-10 pr-10"
              />
              <div className="absolute right-3 top-1/2 -translate-y-1/2">
                {usernameStatus === 'checking' && <Loader2 className="h-4 w-4 animate-spin text-muted-foreground" />}
                {usernameStatus === 'available' && <CheckCircle2 className="h-4 w-4 text-green-600" />}
                {usernameStatus === 'taken' && <XCircle className="h-4 w-4 text-destructive" />}
              </div>
            </div>
            {usernameStatus === 'taken' && <p className="text-sm text-destructive">Username is taken</p>}
            {usernameStatus === 'available' && <p className="text-sm text-green-600">Username is available</p>}
          </div>
        </div>

        {!updateMode && <div className="grid grid-cols-1 md:grid-cols-2 gap-4 md:gap-6 pt-4">
          <div className="space-y-2">
            <Label htmlFor="password">Password <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
            <div className="relative">
              <Lock className="pointer-events-none absolute z-10 left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
              <PasswordInput
                id="password"
                maxLength={72}
                value={form.password}
                onChange={e => setField('password', e.target.value)}
                placeholder="Create a strong password"
                className={`pl-10 pr-20 ${errors.password ? 'border-destructive' : ''}`}
              />
              {form.password && (
                <div className="pointer-events-none absolute right-12 top-1/2 -translate-y-1/2">
                  {allPasswordRulesPassed ? <CheckCircle2 className="h-4 w-4 text-green-600" /> : <XCircle className="h-4 w-4 text-amber-500" />}
                </div>
              )}
            </div>
            {errors.password && <p className="text-sm text-destructive">{errors.password}</p>}
            {/* Password strength indicators */}
            {passwordChecks && (
              <div className="space-y-1 mt-2">
                {passwordChecks.map((rule) => (
                  <div key={rule.label} className="flex items-center gap-1.5 text-xs">
                    {rule.passed ? (
                      <CheckCircle2 className="h-3 w-3 text-green-600 shrink-0" />
                    ) : (
                      <XCircle className="h-3 w-3 text-muted-foreground shrink-0" />
                    )}
                    <span className={rule.passed ? 'text-green-700 dark:text-green-400' : 'text-muted-foreground'}>
                      {rule.label}
                    </span>
                  </div>
                ))}
              </div>
            )}
          </div>
          <div className="space-y-2">
            <Label htmlFor="confirmPassword">Confirm Password <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
            <div className="relative">
              <Lock className="pointer-events-none absolute z-10 left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
              <PasswordInput
                id="confirmPassword"
                maxLength={72}
                value={form.confirmPassword}
                onChange={e => setField('confirmPassword', e.target.value)}
                placeholder="Re-enter password"
                className={`pl-10 pr-20 ${errors.confirmPassword ? 'border-destructive' : ''}`}
              />
              {passwordsMatch !== null && (
                <div className="pointer-events-none absolute right-12 top-1/2 -translate-y-1/2">
                  {passwordsMatch ? <CheckCircle2 className="h-4 w-4 text-green-600" /> : <XCircle className="h-4 w-4 text-destructive" />}
                </div>
              )}
            </div>
            {errors.confirmPassword && <p className="text-sm text-destructive">{errors.confirmPassword}</p>}
          </div>
        </div>}
      </div>
    </div>
  );
}
