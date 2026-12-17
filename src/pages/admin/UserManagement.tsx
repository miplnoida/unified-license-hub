import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { passwordWhitespaceError } from '@/lib/passwordWhitespace';
import { acceptUploadFiles, reportUploadError, uploadAccept, uploadFileError } from '@/lib/uploadRules';
import { useState, useEffect, useMemo } from 'react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { DataTableShell, Column } from '@/components/shared/DataTableShell';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { StatCard } from '@/components/dashboard/StatCard';
import {
  Dialog, DialogContent, DialogHeader, DialogTitle, DialogFooter, DialogDescription,
} from '@/components/ui/dialog';
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Separator } from '@/components/ui/separator';
import { Card, CardContent } from '@/components/ui/card';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import Swal from 'sweetalert2';
import {
  Users, Shield, UserCheck, UserX, Edit, Lock, Unlock, Plus, Copy, KeyRound, RefreshCw, Upload, User as UserIcon, ShieldCheck,
} from 'lucide-react';
import { RowActionsMenu } from '@/components/common/RowActionsMenu';
import { useRoles, DynamicRole } from '@/hooks/useRoles';
import { Avatar, AvatarImage, AvatarFallback } from '@/components/ui/avatar';
import { useQueryClient } from '@tanstack/react-query';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';

interface UserRecord {
  id: string;
  full_name: string;
  email: string;
  entity_name: string;
  user_type: string;
  role: string;
  status: string;
  created_at: string;
  app_role?: string;
  gender?: string;
  role_id?: string;
  dynamic_role_ids?: string[];
  avatar_url?: string | null;
  regulator_id?: string | null;
}

interface RegulatorOption {
  id: string;
  name: string;
}

function generatePassword(length = 14): string {
  const upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  const lower = 'abcdefghijklmnopqrstuvwxyz';
  const digits = '0123456789';
  const special = '!@#$%&*';
  const all = upper + lower + digits + special;
  const chars = [
    upper[Math.floor(Math.random() * upper.length)],
    lower[Math.floor(Math.random() * lower.length)],
    digits[Math.floor(Math.random() * digits.length)],
    special[Math.floor(Math.random() * special.length)],
  ];
  for (let i = chars.length; i < length; i++) {
    chars.push(all[Math.floor(Math.random() * all.length)]);
  }
  for (let i = chars.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [chars[i], chars[j]] = [chars[j], chars[i]];
  }
  return chars.join('');
}

const emptyForm = {
  first_name: '',
  middle_name: '',
  last_name: '',
  email: '',
  role_ids: [] as string[],
  gender: '',
  avatar_url: '' as string,
  regulator_id: '',
};

async function uploadAvatarFile(file: File, userId: string): Promise<string | null> {
  if (file.size > 5 * 1024 * 1024) {
    toast.error('Image must be under 5MB');
    return null;
  }
  const formatError = await uploadFileError(file, 'image');
  reportUploadError('user-photo', formatError);
  if (formatError) return null;
  const ext = file.name.split('.').pop()?.toLowerCase() || 'png';
  const path = `${userId}/${Date.now()}.${ext}`;
  const { error } = await supabase.storage
    .from('avatars')
    .upload(path, file, { cacheControl: '3600', upsert: true });
  if (error) {
    toast.error(error.message);
    return null;
  }
  const { data } = supabase.storage.from('avatars').getPublicUrl(path);
  return data.publicUrl;
}

export default function UserManagement() {
  const qc = useQueryClient();
  const [users, setUsers] = useState<UserRecord[]>([]);
  const [loading, setLoading] = useState(true);
  const [createDialogOpen, setCreateDialogOpen] = useState(false);
  const [editDialog, setEditDialog] = useState(false);
  const [editingUser, setEditingUser] = useState<UserRecord | null>(null);
  const [newRole, setNewRole] = useState('');
  const [selectedRoleIds, setSelectedRoleIds] = useState<string[]>([]);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState(emptyForm);
  // Role assignment is authorised only by role_management.assign_role (same key the server enforces).
  const { hasPermission } = useUserDynamicPermissions();
  const canAssignRoles = hasPermission('role_management', 'assign_role');
  const [generatedPassword, setGeneratedPassword] = useState('');
  const [credentialsDialog, setCredentialsDialog] = useState(false);
  const [createdEmail, setCreatedEmail] = useState('');
  const [setupEmailStatus, setSetupEmailStatus] = useState<string>('not_requested');
  const [resetPasswordDialog, setResetPasswordDialog] = useState(false);
  const [resetUserId, setResetUserId] = useState('');
  const [resetUserEmail, setResetUserEmail] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [profileDialog, setProfileDialog] = useState(false);
  const [profileForm, setProfileForm] = useState({ full_name: '', email: '', avatar_url: '' as string, regulator_id: '' as string });
  const [uploadingAvatar, setUploadingAvatar] = useState(false);
  const [pendingAvatarFile, setPendingAvatarFile] = useState<File | null>(null);
  const [pendingAvatarPreview, setPendingAvatarPreview] = useState<string>('');
  const [regulators, setRegulators] = useState<RegulatorOption[]>([]);

  const { data: dynamicRoles = [] } = useRoles();

  useEffect(() => {
    supabase.from('regulators').select('id, name').order('name').then(({ data }) => {
      setRegulators((data ?? []) as RegulatorOption[]);
    });
  }, []);

  const regulatorMap = useMemo(() => {
    const m: Record<string, string> = {};
    for (const r of regulators) m[r.id] = r.name;
    return m;
  }, [regulators]);

  const loadUsers = async () => {
    setLoading(true);
    const { data: profiles, error } = await supabase
      .from('profiles')
      .select('*')
      .order('created_at', { ascending: false });

    if (error) {
      toast.error('Failed to load users');
      setLoading(false);
      return;
    }

    // Role assignments come from the canonical security tables. `user_roles`
    // is read only for the coarse app_role label used by the list filter.
    const [{ data: roles }, { data: sur }] = await Promise.all([
      supabase.from('user_roles').select('user_id, role'),
      supabase.from('sec_user_roles' as any).select('user_id, role_id').eq('status', 'active'),
    ]);

    const roleMap: Record<string, string> = {};
    (roles || []).forEach((r: any) => { roleMap[r.user_id] = r.role; });

    const dynMap: Record<string, string[]> = {};
    ((sur as any[]) || []).forEach((r: any) => {
      if (!dynMap[r.user_id]) dynMap[r.user_id] = [];
      dynMap[r.user_id].push(r.role_id);
    });

    const INTERNAL_ROLES = new Set([
      'super_admin', 'admin', 'supervisor', 'licensing_officer', 'analyst', 'developer',
    ]);
    const EXCLUDED_USER_TYPES = new Set(['primary', 'secondary', 'pre_licensee', 'applicant']);

    const mapped = (profiles || []).map((p: any) => ({
      ...p,
      app_role: roleMap[p.id] || 'applicant',
      dynamic_role_ids: dynMap[p.id] || (p.role_id ? [p.role_id] : []),
    }));

    // Employee Management = internal/admin/regulator staff only.
    // Include if user_type is an internal type ('employee'/'internal_employee'),
    // OR the user holds an internal app_role (covers legacy rows where
    // user_type was incorrectly set to 'primary' but the role is internal).
    // Exclude licensee primary/secondary, applicants and pre-licensees outright.
    const filtered = mapped.filter((u: any) => {
      if (EXCLUDED_USER_TYPES.has(u.user_type) && !INTERNAL_ROLES.has(u.app_role)) return false;
      if (u.user_type === 'employee' || u.user_type === 'internal_employee') return true;
      if (INTERNAL_ROLES.has(u.app_role)) return true;
      return false;
    });

    setUsers(filtered);
    setLoading(false);
  };

  useEffect(() => { loadUsers(); }, []);

  const toggleStatus = async (u: UserRecord) => {
    const next = u.status === 'active' ? 'inactive' : 'active';
    if (next === 'inactive') {
      const res = await Swal.fire({
        title: 'Deactivate employee?',
        text: `${u.full_name || u.email || 'This employee'} will no longer be able to sign in until reactivated.`,
        icon: 'warning',
        showCancelButton: true,
        confirmButtonText: 'Yes, deactivate',
        cancelButtonText: 'Cancel',
        focusCancel: true,
      });
      if (!res.isConfirmed) return;
    }
    // Status and sign-in block change together server-side: a profile-only
    // update left deactivated employees able to sign in.
    const { data: res, error } = await supabase.functions.invoke('toggle-user-status', {
      body: { user_id: u.id, status: next },
    });
    if (error || !res?.success) { toast.error(res?.error || error?.message || 'Failed to update status'); return; }
    setUsers(prev => prev.map(x => x.id === u.id ? { ...x, status: next } : x));
    toast.success(`User ${next === 'active' ? 'activated' : 'deactivated'}`);
  };

  const openRoleEdit = async (u: UserRecord) => {
    setEditingUser(u);
    // Prefer the canonical sec_user_roles, fallback to row-cached IDs.
    const { data: sur } = await supabase
      .from('sec_user_roles' as any)
      .select('role_id')
      .eq('user_id', u.id)
      .eq('status', 'active');
    const ids = ((sur as any[]) || []).map(r => r.role_id);
    if (ids.length > 0) {
      setSelectedRoleIds(ids);
    } else if (u.dynamic_role_ids && u.dynamic_role_ids.length > 0) {
      setSelectedRoleIds(u.dynamic_role_ids);
    } else if (u.role_id) {
      setSelectedRoleIds([u.role_id]);
    } else {
      setSelectedRoleIds([]);
    }
    setEditDialog(true);
  };

  const handleRoleSave = async () => {
    if (!editingUser || selectedRoleIds.length === 0) {
      toast.error('Please select at least one role');
      return;
    }
    setSaving(true);

    const selectedDynamicRoles = dynamicRoles.filter(r => selectedRoleIds.includes(r.id));
    const primaryRole = selectedDynamicRoles[0];
    if (!primaryRole) {
      toast.error('Selected role(s) could not be resolved. Please reload and try again.');
      setSaving(false);
      return;
    }

    // One atomic, audited server-side call. `sec_assign_user_roles` replaces
    // the whole assignment set, mirrors the legacy tables, keeps
    // profiles.role_id / user_roles consistent and protects the break-glass
    // Super Administrator. No multi-table client writes.
    const { error } = await supabase.rpc('sec_assign_user_roles' as any, {
      p_user_id: editingUser.id,
      p_role_ids: selectedRoleIds,
    });
    if (error) {
      toast.error(
        error.message?.includes('last_break_glass_admin_protected')
          ? 'The last break-glass Super Administrator cannot lose that role.'
          : error.message?.includes('break_glass_role_protected')
            ? 'Only a Super Administrator can grant or revoke the break-glass role.'
            : error.message?.includes('role_not_grantable')
              ? 'Only a Super Administrator can grant or remove one of the selected roles.'
              : error.message?.includes('target_not_manageable')
                ? 'This account is outside your scope, or is a protected account.'
                : error.message?.includes('not_authorized')
                  ? 'You do not have permission to assign roles.'
                  : error.message?.includes('last_super_admin_protected')
                    ? 'The last Super Administrator cannot lose that level.'
                    : error.message || 'Failed to assign roles',
      );
      setSaving(false);
      return;
    }

    setUsers(prev => prev.map(x => x.id === editingUser.id ? {
      ...x,
      app_role: primaryRole.system_role,
      role_id: primaryRole.id,
      dynamic_role_ids: selectedDynamicRoles.map(r => r.id),
    } : x));
    qc.invalidateQueries({ queryKey: ['sec-context'], refetchType: 'all' });
    qc.invalidateQueries({ queryKey: ['role-user-counts'] });
    toast.success(`${selectedDynamicRoles.length} role(s) assigned`);
    setSaving(false);
    setEditDialog(false);
  };

  const openProfileEdit = (u: UserRecord) => {
    setEditingUser(u);
    setProfileForm({ full_name: u.full_name || '', email: u.email || '', avatar_url: u.avatar_url || '', regulator_id: u.regulator_id || '' });
    setProfileDialog(true);
  };

  const handleProfileAvatarUpload = async (file: File) => {
    if (!editingUser) return;
    setUploadingAvatar(true);
    const url = await uploadAvatarFile(file, editingUser.id);
    if (url) setProfileForm(p => ({ ...p, avatar_url: url }));
    setUploadingAvatar(false);
  };

  const handleProfileSave = async () => {
    if (!editingUser) return;
    if (!profileForm.full_name.trim()) {
      toast.error('Name is required');
      return;
    }
    const nextEmail = profileForm.email.trim().toLowerCase();
    const emailChanged = nextEmail !== (editingUser.email || '').trim().toLowerCase();
    if (emailChanged && !/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(nextEmail)) {
      toast.error('Enter a valid email address');
      return;
    }
    setSaving(true);
    if (emailChanged) {
      // The sign-in address is replaced on the server; the old address stops working.
      const res = await supabase.functions.invoke('manage-web-user', {
        body: { action: 'change_email', user_id: editingUser.id, updates: { email: nextEmail } },
      });
      let message = (res.data as any)?.error as string | undefined;
      if (!message && res.error) {
        try { message = (await (res.error as any).context?.json?.())?.error; } catch { /* fall through */ }
        message = message || 'The email could not be changed. Nothing was saved.';
      }
      if (message) {
        toast.error(message);
        setSaving(false);
        return;
      }
    }
    const { error } = await supabase
      .from('profiles')
      .update({
        full_name: profileForm.full_name.trim(),
        avatar_url: profileForm.avatar_url || null,
        regulator_id: profileForm.regulator_id || null,
      } as any)
      .eq('id', editingUser.id);
    if (error) {
      toast.error(error.message);
      setSaving(false);
      return;
    }
    setUsers(prev => prev.map(x => x.id === editingUser.id ? {
      ...x,
      email: emailChanged ? nextEmail : x.email,
      full_name: profileForm.full_name.trim(),
      avatar_url: profileForm.avatar_url || null,
      regulator_id: profileForm.regulator_id || null,
    } : x));
    toast.success(emailChanged ? 'Profile updated. The employee now signs in with the new email.' : 'Profile updated');
    setSaving(false);
    setProfileDialog(false);
  };

  const openCreate = () => {
    setForm(emptyForm);
    setPendingAvatarFile(null);
    setPendingAvatarPreview('');
    setGeneratedPassword(generatePassword());
    setCreateDialogOpen(true);
  };

  const handleCreate = async () => {
    if (!form.first_name || !form.last_name || !form.email || form.role_ids.length === 0) {
      toast.error('First Name, Last Name, Email, and at least one Role are required');
      return;
    }

    const selected = dynamicRoles.filter(r => form.role_ids.includes(r.id));
    if (selected.length === 0) { toast.error('Please select a valid role'); return; }
    const primary = selected[0];

    const fullName = [form.first_name, form.middle_name, form.last_name].filter(Boolean).join(' ');
    setSaving(true);

    try {
      const { data: { session } } = await supabase.auth.getSession();
      const res = await supabase.functions.invoke('create-web-user', {
        body: {
          email: form.email,
          password: generatedPassword,
          full_name: fullName,
          user_type: 'employee',
          send_email: true,
          entity_name: '',
          // Do NOT pass elevated `role`; let the edge function pick a safe baseline
          // and rely on user_dynamic_roles for actual permissions.
          role_id: primary.id,
          role_ids: form.role_ids,
          gender: form.gender || null,
          regulator_id: form.regulator_id || null,
        },
        headers: { Authorization: `Bearer ${session?.access_token || ''}` },
      });

      if (res.data?.user) {
        const newUserId = res.data.user.id;
        if (pendingAvatarFile && newUserId) {
          const url = await uploadAvatarFile(pendingAvatarFile, newUserId);
          if (url) {
            await supabase.from('profiles').update({ avatar_url: url } as any).eq('id', newUserId);
          }
        }
        setCreatedEmail(form.email);
        setSetupEmailStatus(res.data.setup_email?.status || 'not_requested');
        setCreateDialogOpen(false);
        setCredentialsDialog(true);
        loadUsers();
      } else {
        // Edge function returned non-2xx; try to extract the real error message from the response body
        let detail: string | undefined = res.data?.error;
        const ctx: any = (res.error as any)?.context;
        if (!detail && ctx && typeof ctx.json === 'function') {
          try { const body = await ctx.json(); detail = body?.error; } catch { /* ignore */ }
        }
        toast.error(detail || res.error?.message || 'Failed to create user');
      }
    } catch (err: any) {
      let detail: string | undefined;
      const ctx: any = err?.context;
      if (ctx && typeof ctx.json === 'function') {
        try { const body = await ctx.json(); detail = body?.error; } catch { /* ignore */ }
      }
      toast.error(detail || err?.message || 'Failed to create user');
    }
    setSaving(false);
  };

  // Test identities have no mailbox, so only they keep a staff-set temporary password.
  const resetIsTestAccount = /^qa-e\d+[-a-z0-9]*@|@qa\.olras\.invalid$/i.test(resetUserEmail || '');

  const openResetPassword = (u: UserRecord) => {
    setResetUserId(u.id);
    setResetUserEmail(u.email);
    setNewPassword(generatePassword());
    setResetPasswordDialog(true);
  };

  const handleResetPassword = async () => {
    const whitespaceError = passwordWhitespaceError(newPassword);
    if (whitespaceError) { toast.error(whitespaceError); return; }
    setSaving(true);
    try {
      const { data: { session } } = await supabase.auth.getSession();
      const res = await supabase.functions.invoke('toggle-user-status', {
        body: { user_id: resetUserId, action: 'reset_password', new_password: newPassword },
        headers: { Authorization: `Bearer ${session?.access_token || ''}` },
      });
      if (res.data?.success) {
        toast.success(resetIsTestAccount ? 'Temporary password set' : 'A one-time link to set a new password was sent to the user');
        setResetPasswordDialog(false);
      } else {
        toast.error(res.data?.error || 'Failed to reset password');
      }
    } catch {
      toast.error('Failed to reset password');
    }
    setSaving(false);
  };

  const copyToClipboard = (text: string) => {
    navigator.clipboard.writeText(text);
    toast.success('Copied to clipboard');
  };

  const getRoleNames = (u: UserRecord): string[] => {
    const ids = u.dynamic_role_ids && u.dynamic_role_ids.length > 0
      ? u.dynamic_role_ids
      : (u.role_id ? [u.role_id] : []);
    if (ids.length > 0) {
      const names = ids
        .map(id => dynamicRoles.find(r => r.id === id)?.name)
        .filter(Boolean) as string[];
      if (names.length > 0) return names;
    }
    return [(u.app_role || 'applicant').replace(/_/g, ' ')];
  };

  const activeCount = users.filter(u => u.status === 'active').length;
  const inactiveCount = users.filter(u => u.status !== 'active').length;
  const adminCount = users.filter(u => u.app_role === 'super_admin' || u.app_role === 'admin').length;

  const columns: Column<UserRecord>[] = [
    {
      key: 'full_name', label: 'Employee', render: (r) => {
        const initials = (r.full_name || r.email || '?').split(' ').map(n => n[0]).filter(Boolean).join('').slice(0, 2).toUpperCase();
        return (
          <div className="flex items-center gap-3">
            <Avatar className="h-9 w-9">
              {r.avatar_url ? <AvatarImage src={r.avatar_url} alt={r.full_name || r.email} /> : null}
              <AvatarFallback className="bg-primary/10 text-primary font-medium text-sm">{initials}</AvatarFallback>
            </Avatar>
            <div>
              <p className="font-medium text-foreground">{r.full_name || '—'}</p>
              <p className="text-sm text-muted-foreground">{r.email}</p>
            </div>
          </div>
        );
      }
    },
    {
      key: 'app_role' as any, label: 'Roles', render: (r) => {
        const names = getRoleNames(r);
        return (
          <div className="flex flex-wrap gap-1">
            {names.map((n, i) => (
              <Badge key={i} variant="outline" className="capitalize">{n}</Badge>
            ))}
          </div>
        );
      }
    },
    {
      key: 'user_type', label: 'Type', render: (r) => (
        <Badge variant={r.user_type === 'primary' ? 'default' : 'secondary'} className="capitalize">{r.user_type}</Badge>
      )
    },
    { key: 'entity_name', label: 'Entity', render: (r) => <span className="text-sm">{r.entity_name || '—'}</span> },
    {
      key: 'regulator_id' as any, label: 'Regulator', render: (r) => (
        r.regulator_id
          ? <Badge variant="outline" className="text-xs">{regulatorMap[r.regulator_id] ?? '—'}</Badge>
          : <span className="text-xs text-muted-foreground">—</span>
      )
    },
    {
      key: 'created_at', label: 'Joined', render: (r) => (
        <span className="text-sm text-muted-foreground">{new Date(r.created_at).toLocaleDateString()}</span>
      )
    },
    {
      key: 'status', label: 'Status', render: (r) => (
        <Badge variant={r.status === 'active' ? 'default' : 'secondary'} className="capitalize">{r.status}</Badge>
      )
    },
    {
      key: 'actions' as any, label: '', render: (r) => (
        <RowActionsMenu actions={[
          { label: 'Edit profile', icon: Edit, onClick: () => openProfileEdit(r) },
          ...(canAssignRoles ? [{ label: 'Edit roles', icon: ShieldCheck, onClick: () => openRoleEdit(r) }] : []),
          { label: 'Reset password', icon: KeyRound, onClick: () => openResetPassword(r) },
          { label: r.status === 'active' ? 'Deactivate' : 'Activate', icon: r.status === 'active' ? Lock : Unlock, onClick: () => toggleStatus(r), separator: true },
        ]} />
      )
    },
  ];

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader
          title="Employee Management"
          description="Manage internal/admin/regulator employee accounts, profiles, roles, and access. (Primary Users for licensee entities are managed from the Entity detail page.)"
          actions={
            <Button data-rbac="user_management.create" onClick={openCreate}>
              <Plus className="h-4 w-4 mr-2" />Create Employee
            </Button>
          }
        />

        <div className="grid grid-cols-2 md:grid-cols-4 gap-4 animate-slide-up delay-100">
          <StatCard title="Total Users" value={users.length} icon={<Users className="h-6 w-6" />} />
          <StatCard title="Active" value={activeCount} icon={<UserCheck className="h-6 w-6" />} variant="success" />
          <StatCard title="Inactive" value={inactiveCount} icon={<UserX className="h-6 w-6" />} variant="warning" />
          <StatCard title="Admins" value={adminCount} icon={<Shield className="h-6 w-6" />} variant="primary" />
        </div>

        <div className="animate-slide-up delay-200">
          <DataTableShell columns={columns} data={users} searchPlaceholder="Search employees..." />
        </div>
      </div>

      {/* ─── Create Employee Dialog ─── */}
      <Dialog open={createDialogOpen} onOpenChange={setCreateDialogOpen}>
        <DialogContent className="max-w-2xl max-h-[85vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>Create Employee</DialogTitle>
            <DialogDescription>Add a new admin or regulator employee to the system.</DialogDescription>
          </DialogHeader>

          <div className="space-y-6 py-2">
            {/* Section 1: Login Information */}
            <div>
              <h3 className="text-sm font-semibold text-foreground mb-4 flex items-center gap-2">
                <Shield className="h-4 w-4 text-primary" /> Login Information
              </h3>
              <div className="grid grid-cols-3 gap-4">
                <div className="space-y-2">
                  <Label>First Name <span className="text-destructive">*</span></Label>
                  <Input value={form.first_name} onChange={e => setForm(p => ({ ...p, first_name: e.target.value }))} placeholder="First name" />
                </div>
                <div className="space-y-2">
                  <Label>Middle Name</Label>
                  <Input value={form.middle_name} onChange={e => setForm(p => ({ ...p, middle_name: e.target.value }))} placeholder="Middle name" />
                </div>
                <div className="space-y-2">
                  <Label>Last Name <span className="text-destructive">*</span></Label>
                  <Input value={form.last_name} onChange={e => setForm(p => ({ ...p, last_name: e.target.value }))} placeholder="Last name" />
                </div>
              </div>

              <div className="grid grid-cols-2 gap-4 mt-4">
                <div className="space-y-2">
                  <Label>Email (Username) <span className="text-destructive">*</span></Label>
                  <Input type="email" value={form.email} onChange={e => setForm(p => ({ ...p, email: e.target.value }))} placeholder="employee@company.com" />
                </div>
                <div className="space-y-2">
                  <Label>Gender</Label>
                  <Select value={form.gender} onValueChange={v => setForm(p => ({ ...p, gender: v }))}>
                    <SelectTrigger><SelectValue placeholder="Select gender" /></SelectTrigger>
                    <SelectContent>
                      <SelectItem value="male">Male</SelectItem>
                      <SelectItem value="female">Female</SelectItem>
                      <SelectItem value="other">Other</SelectItem>
                    </SelectContent>
                  </Select>
                </div>
              </div>

              <div className="mt-4 space-y-2">
                <Label>Regulator</Label>
                <Select
                  value={form.regulator_id || '__none__'}
                  onValueChange={(v) => setForm(p => ({ ...p, regulator_id: v === '__none__' ? '' : v }))}
                >
                  <SelectTrigger aria-label="Regulator for the new employee"><SelectValue placeholder="Not assigned to a regulator" /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="__none__">Not assigned</SelectItem>
                    {regulators.map(r => (
                      <SelectItem key={r.id} value={r.id}>{r.name}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
                <p className="text-xs text-muted-foreground">
                  Required unless you are a Super Administrator: the new employee must be placed in a regulator you are assigned to.
                </p>
              </div>

              <div className="mt-4 space-y-2">
                <Label>Profile Picture</Label>
                <div className="flex items-center gap-4">
                  <Avatar className="h-16 w-16">
                    {pendingAvatarPreview ? <AvatarImage src={pendingAvatarPreview} alt="preview" /> : null}
                    <AvatarFallback className="bg-muted"><UserIcon className="h-6 w-6 text-muted-foreground" /></AvatarFallback>
                  </Avatar>
                  <div className="flex flex-col gap-2">
                    <input
                      id="create-avatar-input"
                      type="file"
                      accept={uploadAccept('image')}
                      className="hidden"
                      onChange={(e) => {
                        const f = e.target.files?.[0];
                        e.target.value = '';
                        if (!f) return;
                        if (f.size > 5 * 1024 * 1024) { toast.error('Image must be under 5MB'); return; }
                        void acceptUploadFiles([f], 'image', 'user-photo').then(ok => {
                          if (!ok[0]) return;
                          setPendingAvatarFile(ok[0]);
                          setPendingAvatarPreview(URL.createObjectURL(ok[0]));
                        });
                      }}
                    />
                    <div className="flex gap-2">
                      <Button data-rbac="user_management.edit" type="button" variant="outline" size="sm" onClick={() => document.getElementById('create-avatar-input')?.click()}>
                        <Upload className="h-4 w-4 mr-2" /> Choose Image
                      </Button>
                      {pendingAvatarPreview && (
                        <Button data-rbac="user_management.delete" type="button" variant="ghost" size="sm" onClick={() => { setPendingAvatarFile(null); setPendingAvatarPreview(''); }}>
                          Remove
                        </Button>
                      )}
                    </div>
                    <p className="text-xs text-muted-foreground">Optional, up to 5MB.</p>
                    <UploadRuleNote field="user-photo" rule="image" />
                  </div>
                </div>
              </div>


              <div className="mt-4 space-y-2">
                <Label>Roles <span className="text-destructive">*</span></Label>
                <div className="grid grid-cols-2 gap-2 max-h-[240px] overflow-y-auto border rounded-lg p-3">
                  {dynamicRoles.map(r => {
                    const isSelected = form.role_ids.includes(r.id);
                    return (
                      <label key={r.id} className={`flex items-center gap-2 p-2 rounded cursor-pointer text-sm transition-colors ${isSelected ? 'bg-primary/10 border border-primary/30' : 'hover:bg-muted'}`}>
                        <input
                          type="checkbox"
                          checked={isSelected}
                          onChange={() => {
                            setForm(p => ({
                              ...p,
                              role_ids: p.role_ids.includes(r.id)
                                ? p.role_ids.filter(id => id !== r.id)
                                : [...p.role_ids, r.id],
                            }));
                          }}
                          className="rounded"
                        />
                        <span>{r.name}</span>
                      </label>
                    );
                  })}
                </div>
                <p className="text-xs text-muted-foreground">{form.role_ids.length} role(s) selected</p>
              </div>

              <div className="mt-4 space-y-2">
                <Label>Auto-Generated Password</Label>
                <div className="flex gap-2">
                  <Input value={generatedPassword} readOnly className="font-mono bg-muted" />
                  <Button variant="outline" size="icon" onClick={() => setGeneratedPassword(generatePassword())} title="Regenerate">
                    <RefreshCw className="h-4 w-4" />
                  </Button>
                  <Button variant="outline" size="icon" onClick={() => copyToClipboard(generatedPassword)} title="Copy">
                    <Copy className="h-4 w-4" />
                  </Button>
                </div>
                <p className="text-xs text-muted-foreground">Password is auto-generated. Share it securely with the employee.</p>
              </div>
            </div>

          </div>

          <DialogFooter>
            <Button variant="outline" onClick={() => setCreateDialogOpen(false)}>Cancel</Button>
            <Button onClick={handleCreate} disabled={saving}>{saving ? 'Creating...' : 'Create Employee'}</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* ─── Credentials Dialog ─── */}
      <Dialog open={credentialsDialog} onOpenChange={setCredentialsDialog}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle className="flex items-center gap-2">
              <KeyRound className="h-5 w-5 text-primary" /> User Credentials
            </DialogTitle>
            <DialogDescription>
              {setupEmailStatus === 'accepted'
                ? 'Account created. The password-setup email was accepted for sending; inbox delivery is not yet confirmed. The employee sets their own password using the link.'
                : 'Account created, but the password-setup email was not sent. Check email delivery in Settings. The employee can also choose Forgot password on the sign-in page.'}
            </DialogDescription>
          </DialogHeader>
          <Card className="border-primary/20 bg-primary/5">
            <CardContent className="pt-6 space-y-4">
              <div className="flex items-center justify-between">
                <div>
                  <p className="text-xs text-muted-foreground">Email / Username</p>
                  <p className="font-mono text-sm font-medium">{createdEmail}</p>
                </div>
                <Button variant="ghost" size="icon" onClick={() => copyToClipboard(createdEmail)}>
                  <Copy className="h-4 w-4" />
                </Button>
              </div>
              <Separator />
              <div className="flex items-center justify-between">
                <div>
                  <p className="text-xs text-muted-foreground">Password</p>
                  <p className="font-mono text-sm font-medium">{generatedPassword}</p>
                </div>
                <Button variant="ghost" size="icon" onClick={() => copyToClipboard(generatedPassword)}>
                  <Copy className="h-4 w-4" />
                </Button>
              </div>
            </CardContent>
          </Card>
          <DialogFooter>
            <Button onClick={() => setCredentialsDialog(false)}>Done</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* ─── Edit Roles Dialog (Multi-role) ─── */}
      <Dialog open={editDialog} onOpenChange={setEditDialog}>
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle>Manage User Roles</DialogTitle>
            <DialogDescription>Assign one or more roles to this user.</DialogDescription>
          </DialogHeader>
          {editingUser && (
            <div className="space-y-4 py-2">
              <p className="text-sm"><strong>{editingUser.full_name}</strong> ({editingUser.email})</p>
              <div className="space-y-2">
                <Label>Roles</Label>
                <div className="grid grid-cols-2 gap-2 max-h-[300px] overflow-y-auto border rounded-lg p-3">
                  {dynamicRoles.map(r => {
                    const isSelected = selectedRoleIds.includes(r.id);
                    return (
                      <label key={r.id} className={`flex items-center gap-2 p-2 rounded cursor-pointer text-sm transition-colors ${isSelected ? 'bg-primary/10 border border-primary/30' : 'hover:bg-muted'}`}>
                        <input
                          type="checkbox"
                          checked={isSelected}
                          onChange={() => {
                            setSelectedRoleIds(prev =>
                              prev.includes(r.id) ? prev.filter(id => id !== r.id) : [...prev, r.id]
                            );
                          }}
                          className="rounded"
                        />
                        <span>{r.name}</span>
                      </label>
                    );
                  })}
                </div>
                <p className="text-xs text-muted-foreground">{selectedRoleIds.length} role(s) selected</p>
              </div>
            </div>
          )}
          <DialogFooter>
            <Button variant="outline" onClick={() => setEditDialog(false)}>Cancel</Button>
            <PermissionGate module="role_management" action="assign_role">
              <Button data-rbac="role_management.assign_role" onClick={handleRoleSave} disabled={saving}>{saving ? 'Saving...' : 'Save Roles'}</Button>
            </PermissionGate>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* ─── Reset Password Dialog ─── */}
      <Dialog open={resetPasswordDialog} onOpenChange={setResetPasswordDialog}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Reset Password</DialogTitle>
            <DialogDescription>
              {resetIsTestAccount
                ? `Set a temporary password for ${resetUserEmail}`
                : `A one-time link to set a new password will be emailed to ${resetUserEmail}. Nobody else sees the password.`}
            </DialogDescription>
          </DialogHeader>
          {resetIsTestAccount && (
            <div className="space-y-4 py-2">
              <div className="space-y-2">
                <Label>Temporary Password</Label>
                <div className="flex gap-2">
                  <Input value={newPassword} readOnly className="font-mono bg-muted" />
                  <Button variant="outline" size="icon" onClick={() => setNewPassword(generatePassword())}>
                    <RefreshCw className="h-4 w-4" />
                  </Button>
                  <Button variant="outline" size="icon" onClick={() => copyToClipboard(newPassword)}>
                    <Copy className="h-4 w-4" />
                  </Button>
                </div>
              </div>
            </div>
          )}
          <DialogFooter>
            <Button variant="outline" onClick={() => setResetPasswordDialog(false)}>Cancel</Button>
            <Button onClick={handleResetPassword} disabled={saving}>{saving ? 'Resetting...' : 'Reset Password'}</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* ─── Edit Profile (Name & Avatar) Dialog ─── */}
      <Dialog open={profileDialog} onOpenChange={setProfileDialog}>
        <DialogContent className="max-w-md">
          <DialogHeader>
            <DialogTitle>Edit Employee Profile</DialogTitle>
            <DialogDescription>Update name, email and profile picture.</DialogDescription>
          </DialogHeader>
          {editingUser && (
            <div className="space-y-5 py-2">
              <div className="flex items-center gap-4">
                <Avatar className="h-20 w-20">
                  {profileForm.avatar_url ? <AvatarImage src={profileForm.avatar_url} alt={profileForm.full_name} /> : null}
                  <AvatarFallback className="bg-primary/10 text-primary text-lg font-medium">
                    {(profileForm.full_name || editingUser.email || '?').split(' ').map(n => n[0]).filter(Boolean).join('').slice(0, 2).toUpperCase()}
                  </AvatarFallback>
                </Avatar>
                <div className="flex flex-col gap-2">
                  <input
                    id="edit-avatar-input"
                    type="file"
                    accept={uploadAccept('image')}
                    className="hidden"
                    onChange={(e) => {
                      const f = e.target.files?.[0];
                      if (f) handleProfileAvatarUpload(f);
                      e.target.value = '';
                    }}
                  />
                  <div className="flex gap-2">
                    <Button type="button" variant="outline" size="sm" disabled={uploadingAvatar} onClick={() => document.getElementById('edit-avatar-input')?.click()}>
                      <Upload className="h-4 w-4 mr-2" />{uploadingAvatar ? 'Uploading...' : 'Change Photo'}
                    </Button>
                    {profileForm.avatar_url && (
                      <Button data-rbac="user_management.delete" type="button" variant="ghost" size="sm" onClick={() => setProfileForm(p => ({ ...p, avatar_url: '' }))}>
                        Remove
                      </Button>
                    )}
                  </div>
                  <p className="text-xs text-muted-foreground">Up to 5MB.</p>
                  <UploadRuleNote field="user-photo" rule="image" />
                </div>
              </div>

              <div className="space-y-2">
                <Label>Full Name <span className="text-destructive">*</span></Label>
                <Input
                  value={profileForm.full_name}
                  onChange={(e) => setProfileForm(p => ({ ...p, full_name: e.target.value }))}
                  placeholder="Employee full name"
                />
              </div>

              <div className="space-y-2">
                <Label>Email</Label>
                <Input
                  type="email"
                  value={profileForm.email}
                  onChange={(e) => setProfileForm(p => ({ ...p, email: e.target.value }))}
                  placeholder="employee@company.com"
                />
                <p className="text-xs text-muted-foreground">Changing this replaces the sign-in email. The previous email will no longer work.</p>
              </div>

              <div className="space-y-2">
                <Label>Regulator</Label>
                <Select
                  value={profileForm.regulator_id || '__none__'}
                  onValueChange={(v) => setProfileForm(p => ({ ...p, regulator_id: v === '__none__' ? '' : v }))}
                >
                  <SelectTrigger><SelectValue placeholder="Not assigned to a regulator" /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="__none__">Not assigned</SelectItem>
                    {regulators.map(r => (
                      <SelectItem key={r.id} value={r.id}>{r.name}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
                <p className="text-xs text-muted-foreground">
                  When set, this employee only sees Fit &amp; Proper individuals, assessments, committees, votes,
                  conditions, and determinations for their own regulator (segregation of duties). Left
                  &quot;Not assigned&quot; (the default for every existing employee), they see every regulator&apos;s
                  Fit &amp; Proper data.
                </p>
              </div>
            </div>
          )}
          <DialogFooter>
            <Button variant="outline" onClick={() => setProfileDialog(false)}>Cancel</Button>
            <Button onClick={handleProfileSave} disabled={saving || uploadingAvatar}>
              {saving ? 'Saving...' : 'Save Changes'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </DashboardLayout>
  );
}
