import { useState } from 'react';
import { passwordWhitespaceError } from '@/lib/passwordWhitespace';
import { useNavigate } from 'react-router-dom';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { PasswordInput } from '@/components/ui/password-input';
import { Label } from '@/components/ui/label';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { toast } from 'sonner';
import { AlertTriangle, Lock } from 'lucide-react';
import { Alert, AlertDescription } from '@/components/ui/alert';

export default function ChangePassword() {
  const { user, loading, logout } = useAuth();
  const navigate = useNavigate();
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [saving, setSaving] = useState(false);
  const [errors, setErrors] = useState<{ current?: string; new?: string; confirm?: string }>({});

  const isForced = !!user?.forcePasswordChange;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const nextErrors: typeof errors = {};
    if (!currentPassword) nextErrors.current = 'Current Password is required.';
    if (!newPassword) nextErrors.new = 'New Password is required.';
    else if (passwordWhitespaceError(newPassword)) nextErrors.new = passwordWhitespaceError(newPassword);
    else if (newPassword.length < 8) nextErrors.new = 'Password must be at least 8 characters';
    if (!confirmPassword) nextErrors.confirm = 'Confirm Password is required.';
    else if (passwordWhitespaceError(confirmPassword)) nextErrors.confirm = passwordWhitespaceError(confirmPassword);
    else if (newPassword && newPassword !== confirmPassword) nextErrors.confirm = 'Passwords do not match';
    setErrors(nextErrors);
    if (nextErrors.current || nextErrors.new || nextErrors.confirm) {
      document.getElementById(nextErrors.current ? 'current' : nextErrors.new ? 'new' : 'confirm')?.focus();
      return;
    }

    setSaving(true);
    // The password is changed and the "change required" flag cleared by one
    // backend step; the flag is not writable from the browser.
    const { data, error } = await supabase.functions.invoke('complete-password-change', {
      body: { new_password: newPassword, current_password: currentPassword },
    });
    type ChangeResult = { ok?: boolean; code?: string; error_code?: string; message?: string } | null;
    let result: ChangeResult = data as ChangeResult;
    if (error) {
      const ctx = (error as { context?: { json?: () => Promise<unknown> } }).context;
      try { result = ((await ctx?.json?.()) as ChangeResult) ?? null; } catch { result = null; }
    }
    if (!result?.ok) {
      if (result?.code === 'requirement_not_cleared') {
        toast.error('Your password was changed, but the step could not be completed. Please sign in with the new password and try again.');
      } else if (result?.error_code === 'same_password') {
        // The account already uses this password (for example it was set a moment ago from a
        // screen that could not finish the step). The requirement is only cleared by a real change.
        toast.error(isForced
          ? 'This is already your current password. Enter a different new password to finish this step.'
          : 'This is already your current password. Please choose a different one.');
      } else {
        toast.error(result?.message || 'The password could not be changed. Please try again.');
      }
      setSaving(false);
      return;
    }

    toast.success('Password updated successfully');
    setSaving(false);
    // Force a page reload so AuthContext re-fetches user data with updated flag
    window.location.href = '/dashboard';
  };

  if (loading || !user) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-muted/40">
        <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary" />
      </div>
    );
  }

  const content = (
    <div className={isForced ? "min-h-screen flex items-center justify-center bg-muted/40 p-4" : ""}>
      <div className={isForced ? "w-full max-w-lg" : "max-w-lg mt-6"}>
        {!isForced && <PageHeader title="Change Password" />}
        <Card className={isForced ? "mt-0" : "mt-4"}>
          <CardHeader>
            <CardTitle className="flex items-center gap-2">
              <Lock className="h-5 w-5 text-primary" />
              {isForced ? 'Password Change Required' : 'Update Your Password'}
            </CardTitle>
            <CardDescription>
              {isForced
                ? 'Your password was reset by an administrator. You must set a new password to continue.'
                : 'Choose a new password for your account.'}
            </CardDescription>
          </CardHeader>
          <CardContent>
            {isForced && (
              <Alert className="mb-4 border-amber-200 bg-amber-50 text-amber-800">
                <AlertTriangle className="h-4 w-4" />
                <AlertDescription>
                  You are using a temporary password. Please set a new password to access the system.
                </AlertDescription>
              </Alert>
            )}
            <form noValidate onSubmit={handleSubmit} className="space-y-4">
              <div className="space-y-2">
                <Label htmlFor="current">Current Password</Label>
                <PasswordInput id="current" placeholder="Enter current or temporary password" autoComplete="current-password"
                  value={currentPassword} onChange={e => { setCurrentPassword(e.target.value); setErrors(current => ({ ...current, current: undefined })); }}
                  aria-required="true" aria-invalid={Boolean(errors.current)} aria-describedby={errors.current ? 'current-error' : undefined}
                  className={errors.current ? 'border-destructive focus-visible:ring-destructive' : undefined} />
                {errors.current && <p id="current-error" className="text-sm text-destructive" role="alert">{errors.current}</p>}
              </div>
              <div className="space-y-2">
                <Label htmlFor="new">New Password</Label>
                <PasswordInput
                  id="new"
                  placeholder="Enter new password (min 8 characters)"
                  value={newPassword}
                  onChange={(e) => { setNewPassword(e.target.value); setErrors(current => ({ ...current, new: undefined })); }}
                  aria-required="true"
                  aria-invalid={Boolean(errors.new)}
                  aria-describedby={errors.new ? 'new-error' : undefined}
                  className={errors.new ? 'border-destructive focus-visible:ring-destructive' : undefined}
                />
                {errors.new && <p id="new-error" className="text-sm text-destructive" role="alert">{errors.new}</p>}
              </div>
              <div className="space-y-2">
                <Label htmlFor="confirm">Confirm New Password</Label>
                <PasswordInput
                  id="confirm"
                  placeholder="Confirm new password"
                  value={confirmPassword}
                  onChange={(e) => { setConfirmPassword(e.target.value); setErrors(current => ({ ...current, confirm: undefined })); }}
                  aria-required="true"
                  aria-invalid={Boolean(errors.confirm)}
                  aria-describedby={errors.confirm ? 'confirm-error' : undefined}
                  className={errors.confirm ? 'border-destructive focus-visible:ring-destructive' : undefined}
                />
                {errors.confirm && <p id="confirm-error" className="text-sm text-destructive" role="alert">{errors.confirm}</p>}
              </div>
              <Button type="submit" className="w-full" disabled={saving}>
                {saving ? 'Updating...' : 'Update Password'}
              </Button>
              {isForced && (
                <Button
                  type="button"
                  variant="ghost"
                  className="w-full"
                  disabled={saving}
                  onClick={async () => { await logout(); window.location.href = '/login'; }}
                >
                  Sign out
                </Button>
              )}
            </form>
          </CardContent>
        </Card>
      </div>
    </div>
  );

  // If forced, render without dashboard layout
  if (isForced) return content;

  return <DashboardLayout>{content}</DashboardLayout>;
}
