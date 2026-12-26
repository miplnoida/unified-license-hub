import { secureSignIn, SIGN_IN_UNAVAILABLE } from '@/lib/secureSignIn';
import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { formatDateTime } from '@/lib/datetime';
import { passwordWhitespaceError } from '@/lib/passwordWhitespace';
import { reportUploadError, uploadAccept, uploadFileError } from '@/lib/uploadRules';
import { useEffect, useRef, useState } from 'react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { hasCurrentPrimaryUserLink } from '@/lib/primaryUserStatus';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Badge } from '@/components/ui/badge';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { useAuth } from '@/contexts/AuthContext';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Save, Upload, Shield, Clock, Eye, EyeOff, UserCircle, KeyRound, Loader2, Bell } from 'lucide-react';
import NotificationPreferences from '@/pages/profile/NotificationPreferences';
import { useNotificationPreferenceAccess } from '@/hooks/useNotificationPreferenceAccess';
import { Switch } from '@/components/ui/switch';
import { usePpoc } from '@/contexts/PpocContext';
import { nextStepForPasswordLink, type PasswordLinkResult } from '@/lib/passwordLinkOutcome';

export default function Profile() {
  const { user, refreshUser, clear2FAState, mark2FAVerified } = useAuth();
  const { isPpoc, mappedLicensees } = usePpoc();
  const canViewNotificationPreferences = useNotificationPreferenceAccess();
  const fileInputRef = useRef<HTMLInputElement>(null);

  // ---- Personal info ----
  const [fullName, setFullName] = useState('');
  const [email, setEmail] = useState('');
  const [phone, setPhone] = useState('');
  const [phoneError, setPhoneError] = useState('');
  const [department, setDepartment] = useState('');
  const [bio, setBio] = useState('');
  const [avatarUrl, setAvatarUrl] = useState<string | undefined>();
  const [savingProfile, setSavingProfile] = useState(false);
  const [uploadingAvatar, setUploadingAvatar] = useState(false);

  // Primary User status comes only from a current Primary User link to an
  // institution (DEF-E4-23); account type alone never counts.
  const [isPrimaryUser, setIsPrimaryUser] = useState(false);

  useEffect(() => {
    if (!user || (user as any).isPreLicensee) return;
    let cancelled = false;
    (async () => {
      const { data } = await supabase
        .from('entity_user_access')
        .select('access_type, is_active, start_date, end_date')
        .eq('user_id', user.id)
        .eq('access_type', 'primary_user');
      if (!cancelled) setIsPrimaryUser(hasCurrentPrimaryUserLink(data as any));
    })();
    return () => { cancelled = true; };
  }, [user?.id]);

  const profileTable = (user as any)?.isPreLicensee ? 'pre_license_users' : 'profiles';

  useEffect(() => {
    if (!user) return;
    setFullName(user.fullName || '');
    setEmail(user.email || '');
    setPhone((user as any).phone || '');
    setDepartment((user as any).department || '');
    setBio((user as any).bio || '');
    setAvatarUrl((user as any).avatarUrl);
    // Always re-fetch fresh row so saved values (e.g. avatar) survive navigation.
    (async () => {
      const { data } = await (supabase
        .from(profileTable as any) as any)
        .select('full_name, phone, department, bio, avatar_url')
        .eq('id', user.id)
        .maybeSingle();
      if (data) {
        setFullName(data.full_name ?? '');
        setPhone(data.phone ?? '');
        setDepartment(data.department ?? '');
        setBio(data.bio ?? '');
        setAvatarUrl(data.avatar_url ?? undefined);
      }
    })();
  }, [user?.id]);

  const handleAvatarPick = () => fileInputRef.current?.click();


  const handleAvatarUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file || !user) return;
    if (file.size > 5 * 1024 * 1024) { toast.error('Image must be under 5MB'); return; }
    const formatError = await uploadFileError(file, 'image');
    reportUploadError('profile-photo', formatError);
    if (formatError) return;
    setUploadingAvatar(true);
    const ext = file.name.split('.').pop()?.toLowerCase() || 'png';
    const path = `${user.id}/${Date.now()}.${ext}`;
    const { error: upErr } = await supabase.storage
      .from('avatars')
      .upload(path, file, { cacheControl: '3600', upsert: true });
    if (upErr) { toast.error(upErr.message); setUploadingAvatar(false); return; }
    const { data } = supabase.storage.from('avatars').getPublicUrl(path);
    const url = data.publicUrl;
    const { data: updated, error: dbErr } = await (supabase
      .from(profileTable as any) as any)
      .update({ avatar_url: url })
      .eq('id', user.id)
      .select('avatar_url')
      .maybeSingle();
    if (dbErr) { toast.error(dbErr.message); setUploadingAvatar(false); return; }
    if (!updated) { toast.error('Profile row not found — could not save photo.'); setUploadingAvatar(false); return; }
    setAvatarUrl(url);
    await refreshUser();
    toast.success('Profile photo updated');
    setUploadingAvatar(false);
  };

  const handleSaveProfile = async () => {
    if (!user) return;
    if (phone && !/^[0-9]+$/.test(phone)) {
      setPhoneError('Phone number must contain digits only.');
      return;
    }
    setPhoneError('');
    setSavingProfile(true);
    const { data: updated, error } = await (supabase
      .from(profileTable as any) as any)
      .update({
        full_name: fullName,
        phone: phone || null,
        department: department || null,
        bio: bio || null,
      })
      .eq('id', user.id)
      .select('id')
      .maybeSingle();
    setSavingProfile(false);
    if (error) { toast.error(error.message); return; }
    if (!updated) { toast.error('Profile row not found — nothing was saved.'); return; }
    await refreshUser();
    toast.success('Profile updated');
  };

  // ---- Password ----
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showCurrent, setShowCurrent] = useState(false);
  const [showNew, setShowNew] = useState(false);
  const [showConfirm, setShowConfirm] = useState(false);
  const [changing, setChanging] = useState(false);
  const [passwordErrors, setPasswordErrors] = useState<{ current?: string; new?: string; confirm?: string }>({});

  const handleChangePassword = async () => {
    const nextErrors: typeof passwordErrors = {};
    if (!currentPassword) nextErrors.current = 'Current Password is required.';
    if (!newPassword) nextErrors.new = 'New Password is required.';
    else if (passwordWhitespaceError(newPassword)) nextErrors.new = passwordWhitespaceError(newPassword);
    else if (newPassword.length < 8) nextErrors.new = 'New password must be at least 8 characters.';
    if (!confirmPassword) nextErrors.confirm = 'Confirm Password is required.';
    else if (passwordWhitespaceError(confirmPassword)) nextErrors.confirm = passwordWhitespaceError(confirmPassword);
    else if (newPassword && newPassword !== confirmPassword) nextErrors.confirm = 'New passwords do not match.';
    setPasswordErrors(nextErrors);
    const firstError = (['current', 'new', 'confirm'] as const).find(key => nextErrors[key]);
    if (firstError) { document.getElementById(`${firstError}-pw`)?.focus(); return; }
    setChanging(true);
    // Verify current password by re-authenticating
    const check = await secureSignIn(user!.email, currentPassword, true);
    if (check.ok === false) {
      toast.error(check.code === 'invalid_credentials' ? 'Current password is incorrect' : (check.message || SIGN_IN_UNAVAILABLE));
      setChanging(false); return;
    }
    let changed: PasswordLinkResult = null;
    try {
      const { data, error } = await supabase.functions.invoke('complete-password-change', { body: { new_password: newPassword } });
      changed = (data as PasswordLinkResult) ?? null;
      if (error) changed = ((await (error as { context?: { json?: () => Promise<unknown> } }).context?.json?.()) as PasswordLinkResult) ?? null;
    } catch { changed = null; }
    const next = nextStepForPasswordLink(changed);
    if (next.kind === 'stop') { setChanging(false); toast.error(next.message); return; }
    if (next.kind === 'direct_route') {
      const { error } = await supabase.auth.updateUser({ password: newPassword });
      if (error) { setChanging(false); toast.error(error.message); return; }
    }
    setChanging(false);
    toast.success('Password updated successfully.');
    setCurrentPassword(''); setNewPassword(''); setConfirmPassword('');
  };

  // ---- 2FA (Email OTP at login) ----
  const [twoFaEnabled, setTwoFaEnabled] = useState(false);
  const [loadingTwoFaStatus, setLoadingTwoFaStatus] = useState(true);
  const [savingTwoFa, setSavingTwoFa] = useState(false);

  const twoFaTable = (user as any)?.isPreLicensee ? 'pre_license_users' : 'profiles';

  const refetchTwoFa = async () => {
    if (!user) return;
    setLoadingTwoFaStatus(true);
    const { data, error } = await supabase
      .from(twoFaTable as any)
      .select('two_factor_enabled')
      .eq('id', user.id)
      .maybeSingle();
    if (error) console.error('[Profile] 2FA status fetch failed:', error.message);
    setTwoFaEnabled(Boolean((data as any)?.two_factor_enabled));
    setLoadingTwoFaStatus(false);
  };

  useEffect(() => { refetchTwoFa(); }, [user?.id]);

  const handleToggle2FA = async (checked: boolean) => {
    if (!user) return;
    setSavingTwoFa(true);
    const { data, error } = await supabase
      .from(twoFaTable as any)
      .update({ two_factor_enabled: checked } as any)
      .eq('id', user.id)
      .select('two_factor_enabled')
      .maybeSingle();
    setSavingTwoFa(false);
    if (error) {
      console.error('[Profile] 2FA update failed:', error);
      toast.error(error.message || 'Failed to update 2FA setting');
      return;
    }
    if (!data) {
      toast.error('Could not save 2FA setting — profile row not found.');
      return;
    }
    const persisted = Boolean((data as any).two_factor_enabled);
    setTwoFaEnabled(persisted);
    if (persisted !== checked) {
      toast.error('2FA setting did not save correctly. Please try again.');
      return;
    }
    if (persisted) {
      mark2FAVerified(user.id);
      toast.success('Two-factor authentication enabled. You will receive an email code at your next login.');
    } else {
      clear2FAState();
      mark2FAVerified(user.id);
      toast.success('Two-factor authentication disabled.');
    }
    await refetchTwoFa();
  };

  // ---- Sessions ----
  const [sessionsOpen, setSessionsOpen] = useState(false);
  const [signingOutAll, setSigningOutAll] = useState(false);
  const [currentSessionInfo, setCurrentSessionInfo] = useState<{ created: string; expires: string } | null>(null);

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => {
      if (data.session) {
        setCurrentSessionInfo({
          created: formatDateTime((data.session.user.last_sign_in_at || data.session.user.created_at) as string),
          expires: formatDateTime(new Date((data.session.expires_at ?? 0) * 1000).toISOString()),
        });
      }
    });
  }, []);

  const handleSignOutAll = async () => {
    setSigningOutAll(true);
    try {
      const { error } = await supabase.auth.signOut({ scope: 'others' });
      if (error) { toast.error('Could not sign out other devices. Please sign in again and retry.'); return; }
      toast.success('Other sessions revoked. This device stays signed in.');
      setSessionsOpen(false);
    } catch {
      toast.error('Could not sign out other devices. Please try again.');
    } finally {
      setSigningOutAll(false);
    }
  };

  return (
    <DashboardLayout>
      <div className="space-y-6 max-w-4xl">
        <PageHeader title="Profile" description="Manage your account information and security settings." />

        <Tabs defaultValue="details" className="w-full">
          <TabsList className="w-full justify-start border-b rounded-none bg-transparent p-0 h-auto">
            <TabsTrigger value="details" className="rounded-none border-b-2 border-transparent data-[state=active]:border-primary data-[state=active]:bg-transparent data-[state=active]:shadow-none px-4 pb-3 pt-2">
              <UserCircle className="h-4 w-4 mr-2" />Profile Details
            </TabsTrigger>
            <TabsTrigger value="password" className="rounded-none border-b-2 border-transparent data-[state=active]:border-primary data-[state=active]:bg-transparent data-[state=active]:shadow-none px-4 pb-3 pt-2">
              <KeyRound className="h-4 w-4 mr-2" />Change Password
            </TabsTrigger>
            {canViewNotificationPreferences && <TabsTrigger value="notifications" className="rounded-none border-b-2 border-transparent data-[state=active]:border-primary data-[state=active]:bg-transparent data-[state=active]:shadow-none px-4 pb-3 pt-2">
              <Bell className="h-4 w-4 mr-2" />Notifications
            </TabsTrigger>}
          </TabsList>

          <TabsContent value="details" className="mt-6 space-y-6">
            <Card>
              <CardHeader className="flex flex-row items-center justify-between">
                <CardTitle className="text-lg">Personal Information</CardTitle>
                <Button data-rbac="user_management.edit" size="sm" onClick={handleSaveProfile} disabled={savingProfile}>
                  {savingProfile ? <Loader2 className="h-4 w-4 mr-2 animate-spin" /> : <Save className="h-4 w-4 mr-2" />}
                  Save Changes
                </Button>
              </CardHeader>
              <CardContent>
                <div className="flex items-center gap-6 mb-8">
                  <div className="flex h-20 w-20 items-center justify-center rounded-full bg-primary text-primary-foreground text-2xl font-bold overflow-hidden">
                    {avatarUrl ? (
                      <img src={avatarUrl} alt="Avatar" className="h-full w-full object-cover" />
                    ) : (
                      user?.fullName.charAt(0)
                    )}
                  </div>
                  <div>
                    <h3 className="text-lg font-semibold">{user?.fullName}</h3>
                    <Badge variant="secondary" className="capitalize mt-1">{user?.role}</Badge>
                    <input ref={fileInputRef} type="file" accept={uploadAccept('image')} className="hidden" onChange={handleAvatarUpload} />
                    <Button data-rbac="user_management.edit" variant="outline" size="sm" className="ml-3" onClick={handleAvatarPick} disabled={uploadingAvatar}>
                      {uploadingAvatar ? <Loader2 className="h-4 w-4 mr-1 animate-spin" /> : <Upload className="h-4 w-4 mr-1" />}
                      Change Photo
                    </Button>
                    <UploadRuleNote field="profile-photo" rule="image" maxSizeMB={5} />
                  </div>
                </div>
                <div className="grid md:grid-cols-2 gap-6">
                  <div className="space-y-2"><Label>Full Name</Label><Input value={fullName} onChange={e => setFullName(e.target.value)} /></div>
                  <div className="space-y-2"><Label>Email Address</Label><Input type="email" value={email} disabled /></div>
                  <div className="space-y-2">
                    <Label htmlFor="profile-phone">Phone Number</Label>
                    <Input id="profile-phone" type="tel" inputMode="numeric" autoComplete="tel" value={phone}
                      aria-invalid={!!phoneError} aria-describedby={phoneError ? 'profile-phone-error' : undefined}
                      onChange={e => { setPhone(e.target.value.replace(/[^0-9]/g, '')); setPhoneError(''); }} />
                    {phoneError && <p id="profile-phone-error" className="text-sm text-destructive">{phoneError}</p>}
                  </div>
                  <div className="space-y-2"><Label>Department</Label><Input value={department} onChange={e => setDepartment(e.target.value)} /></div>
                  <div className="space-y-2 md:col-span-2"><Label>Bio</Label><Textarea placeholder="Brief description..." value={bio} onChange={e => setBio(e.target.value)} /></div>
                </div>
              </CardContent>
            </Card>

            <Card>
              <CardHeader>
                <CardTitle className="text-lg">Account Roles</CardTitle>
                <CardDescription>
                  Primary User access and PPOC mappings are distinct. PPOC rights only apply through explicit admin mappings — not from your profile role.
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-3">
                <div className="flex items-center justify-between p-3 rounded-lg border">
                  <div>
                    <p className="font-medium">Primary User</p>
                    <p className="text-sm text-muted-foreground">Account owner with direct access to your own licensee entity.</p>
                  </div>
                  <Badge variant={isPrimaryUser ? 'default' : 'secondary'}>
                    {isPrimaryUser ? 'Yes' : 'No'}
                  </Badge>
                </div>
                <div className="p-3 rounded-lg border space-y-2">
                  <div className="flex items-center justify-between">
                    <div>
                      <p className="font-medium">PPOC (Principal Point of Contact)</p>
                      <p className="text-sm text-muted-foreground">Active only through admin-managed PPOC mappings.</p>
                    </div>
                    <Badge variant={isPpoc ? 'default' : 'secondary'}>
                      {isPpoc ? 'Yes' : 'No'}
                    </Badge>
                  </div>
                  {isPpoc && mappedLicensees.length > 0 && (
                    <div className="pt-2 border-t">
                      <p className="text-xs text-muted-foreground mb-1">Mapped entities:</p>
                      <div className="flex flex-wrap gap-1">
                        {mappedLicensees.map(l => (
                          <Badge key={l.licensee_id} variant="outline" className="text-xs">{l.licensee_name}</Badge>
                        ))}
                      </div>
                    </div>
                  )}
                </div>
              </CardContent>
            </Card>

            <Card>
              <CardHeader><CardTitle className="text-lg">Security</CardTitle></CardHeader>
              <CardContent className="space-y-4">
                <div className="flex items-center justify-between p-4 rounded-lg border">
                  <div className="flex items-center gap-3">
                    <Shield className="h-5 w-5 text-muted-foreground" />
                    <div>
                      <p className="font-medium">Two-Factor Authentication</p>
                      <p className="text-sm text-muted-foreground">
                        {loadingTwoFaStatus ? 'Loading…' : twoFaEnabled ? `Enabled — codes sent to ${user?.email}` : 'Not enabled'}
                      </p>
                    </div>
                  </div>
                  <Switch
                    checked={twoFaEnabled}
                    disabled={loadingTwoFaStatus || savingTwoFa}
                    onCheckedChange={handleToggle2FA}
                    aria-label="Toggle two-factor authentication"
                  />

                </div>
                <div className="flex items-center justify-between p-4 rounded-lg border">
                  <div className="flex items-center gap-3">
                    <Clock className="h-5 w-5 text-muted-foreground" />
                    <div><p className="font-medium">Active Sessions</p><p className="text-sm text-muted-foreground">Manage devices signed in to your account</p></div>
                  </div>
                  <Button data-rbac="user_management.edit" variant="outline" size="sm" onClick={() => setSessionsOpen(true)}>Manage</Button>
                </div>
              </CardContent>
            </Card>
          </TabsContent>

          <TabsContent value="password" className="mt-6">
            <Card className="max-w-lg">
              <CardHeader>
                <CardTitle className="text-lg">Change Password</CardTitle>
                <CardDescription>Update your password to keep your account secure.</CardDescription>
              </CardHeader>
              <CardContent className="space-y-5">
                <div className="space-y-2">
                  <Label htmlFor="current-pw">Current Password</Label>
                  <div className="relative">
                    <Input id="current-pw" type={showCurrent ? 'text' : 'password'} placeholder="Enter current password" value={currentPassword} onChange={e => { setCurrentPassword(e.target.value); setPasswordErrors(current => ({ ...current, current: undefined })); }} aria-required="true" aria-invalid={Boolean(passwordErrors.current)} aria-describedby={passwordErrors.current ? 'current-pw-error' : undefined} className={`pr-10 ${passwordErrors.current ? 'border-destructive focus-visible:ring-destructive' : ''}`} />
                    <button type="button" onClick={() => setShowCurrent(!showCurrent)} className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground">
                      {showCurrent ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                    </button>
                  </div>
                  {passwordErrors.current && <p id="current-pw-error" className="text-sm text-destructive" role="alert">{passwordErrors.current}</p>}
                </div>
                <div className="space-y-2">
                  <Label htmlFor="new-pw">New Password</Label>
                  <div className="relative">
                    <Input id="new-pw" type={showNew ? 'text' : 'password'} placeholder="Min. 8 characters" value={newPassword} onChange={e => { setNewPassword(e.target.value); setPasswordErrors(current => ({ ...current, new: undefined })); }} aria-required="true" aria-invalid={Boolean(passwordErrors.new)} aria-describedby={passwordErrors.new ? 'new-pw-error' : undefined} className={`pr-10 ${passwordErrors.new ? 'border-destructive focus-visible:ring-destructive' : ''}`} />
                    <button type="button" onClick={() => setShowNew(!showNew)} className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground">
                      {showNew ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                    </button>
                  </div>
                  {passwordErrors.new && <p id="new-pw-error" className="text-sm text-destructive" role="alert">{passwordErrors.new}</p>}
                </div>
                <div className="space-y-2">
                  <Label htmlFor="confirm-pw">Confirm New Password</Label>
                  <div className="relative">
                    <Input id="confirm-pw" type={showConfirm ? 'text' : 'password'} placeholder="Re-enter new password" value={confirmPassword} onChange={e => { setConfirmPassword(e.target.value); setPasswordErrors(current => ({ ...current, confirm: undefined })); }} aria-required="true" aria-invalid={Boolean(passwordErrors.confirm)} aria-describedby={passwordErrors.confirm ? 'confirm-pw-error' : undefined} className={`pr-10 ${passwordErrors.confirm ? 'border-destructive focus-visible:ring-destructive' : ''}`} />
                    <button type="button" onClick={() => setShowConfirm(!showConfirm)} className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground">
                      {showConfirm ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                    </button>
                  </div>
                  {passwordErrors.confirm && <p id="confirm-pw-error" className="text-sm text-destructive" role="alert">{passwordErrors.confirm}</p>}
                </div>
                <Button onClick={handleChangePassword} disabled={changing} className="w-full mt-2">
                  {changing ? 'Updating…' : 'Update Password'}
                </Button>
              </CardContent>
            </Card>
          </TabsContent>

          {canViewNotificationPreferences && <TabsContent value="notifications" className="mt-6">
            <NotificationPreferences />
          </TabsContent>}
        </Tabs>
      </div>




      {/* Sessions Dialog */}
      <Dialog open={sessionsOpen} onOpenChange={setSessionsOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Active Sessions</DialogTitle>
            <DialogDescription>Manage where you're signed in.</DialogDescription>
          </DialogHeader>
          <div className="space-y-3">
            <div className="p-4 rounded-lg border">
              <div className="flex items-center justify-between">
                <div>
                  <p className="font-medium">Current Session</p>
                  <p className="text-xs text-muted-foreground">This device</p>
                </div>
                <Badge>Active</Badge>
              </div>
              {currentSessionInfo && (
                <div className="mt-3 text-xs text-muted-foreground space-y-1">
                  <div>Signed in: {currentSessionInfo.created}</div>
                  <div>Expires: {currentSessionInfo.expires}</div>
                </div>
              )}
            </div>
            <p className="text-sm text-muted-foreground">
              This device stays signed in. Other open devices return to sign-in when they next check their session.
            </p>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setSessionsOpen(false)}>Close</Button>
            <Button data-rbac="user_management.edit" variant="destructive" onClick={handleSignOutAll} disabled={signingOutAll}>
              {signingOutAll ? <Loader2 className="h-4 w-4 mr-2 animate-spin" /> : null}Sign out of all other sessions
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </DashboardLayout>
  );
}
