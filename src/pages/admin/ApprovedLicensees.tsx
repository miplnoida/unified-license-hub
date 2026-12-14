import { useState, useEffect, useMemo, useCallback } from 'react';
import { useNavigate } from 'react-router-dom';
import { generatedLicenceWarning } from '@/lib/institutionPrimaryUser';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Input } from '@/components/ui/input';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import { Search, Loader2, Download, Eye, ChevronLeft, ChevronRight, Shield, Building2, RefreshCw } from 'lucide-react';
import { LicenseStatusBadge } from '@/lib/licenseStatusBadge';
import { formatTaxonomyLabel } from '@/lib/formatTaxonomyLabel';
import { authorizedExport } from '@/lib/rbac/authorizedExport';

interface ApprovedApp {
  id: string;
  application_number: string;
  applicant_id: string;
  license_type: string;
  approved_at: string | null;
  data: Record<string, unknown>;
}

interface License {
  id: string;
  license_number: string;
  application_id: string;
  status: string;
  issued_at: string;
}

interface Licensee {
  id: string;
  license_id: string | null;
  name: string;
}

interface Profile {
  id: string;
  full_name: string;
  email: string;
}

const PAGE_SIZE = 10;

export default function ApprovedLicensees() {
  const navigate = useNavigate();
  const [apps, setApps] = useState<ApprovedApp[]>([]);
  const [licenses, setLicenses] = useState<License[]>([]);
  const [licensees, setLicensees] = useState<Licensee[]>([]);
  const [profiles, setProfiles] = useState<Profile[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [page, setPage] = useState(0);
  const [generatingFor, setGeneratingFor] = useState<string | null>(null);

  const loadData = useCallback(async () => {
    setLoading(true);
    const [appRes, licRes, profRes, preLicRes, licenseeRes] = await Promise.all([
      supabase.from('applications').select('*').eq('status', 'approved').order('approved_at', { ascending: false }),
      supabase.from('licenses').select('id, license_number, application_id, status, issued_at'),
      supabase.from('profiles').select('id, full_name, email'),
      supabase.from('pre_license_users' as any).select('id, full_name, email'),
      supabase.from('licensees').select('id, license_id, name'),
    ]);
    if (appRes.data) setApps(appRes.data as any);
    if (licRes.data) setLicenses(licRes.data as any);
    if (licenseeRes.data) setLicensees(licenseeRes.data as any);
    setProfiles([...((profRes.data || []) as any), ...((preLicRes.data || []) as any)]);
    setLoading(false);
  }, []);

  useEffect(() => { loadData(); }, [loadData]);

  const getName = (id: string) => profiles.find(p => p.id === id)?.full_name || '—';
  const getLicense = (appId: string) => licenses.find(l => l.application_id === appId);
  const getLicensee = (appId: string) => {
    const lic = getLicense(appId);
    if (!lic) return null;
    return licensees.find(l => l.license_id === lic.id) || null;
  };

  const handleGenerateLicense = async (appId: string) => {
    setGeneratingFor(appId);
    try {
      // Reset status via trusted admin RPC (the prevent-workflow-mutation
      // trigger blocks direct table updates of status / approved_at).
      const { data: resetRes, error: resetErr } = await supabase.rpc(
        'reset_application_for_provisioning' as any,
        { _application_id: appId },
      );
      if (resetErr || (resetRes as any)?.error) {
        toast.error((resetRes as any)?.error || resetErr?.message || 'Failed to reset application');
        setGeneratingFor(null);
        return;
      }

      const { data: { session } } = await supabase.auth.getSession();
      const res = await supabase.functions.invoke('approve-pre-licensee', {
        body: { application_id: appId, comments: 'License generated from approved list' },
      });

      if (res.error) {
        let detail: string | undefined;
        const ctx: any = (res.error as any)?.context;
        if (ctx && typeof ctx.json === 'function') {
          try { const body = await ctx.json(); detail = body?.error; } catch { /* ignore */ }
        }
        toast.error('Failed to generate license: ' + (detail || res.error.message));
      } else if (res.data?.success) {
        toast.success(`License ${res.data.license_number} generated successfully`);
        // Licence issue never creates a portal user; say so when the institution still needs one.
        const warning = generatedLicenceWarning(res.data);
        if (warning) {
          const path = warning.webUsersPath;
          toast.warning(warning.text, path ? {
            action: { label: 'Open Web Users', onClick: () => navigate(path) },
          } : undefined);
        }
        await loadData();
      } else {
        toast.error(res.data?.error || 'Unknown error');
      }
    } catch (err: any) {
      toast.error(err.message || 'Failed to generate license');
    } finally {
      setGeneratingFor(null);
    }
  };

  const filtered = useMemo(() => {
    if (!search) return apps;
    const q = search.toLowerCase();
    return apps.filter(a => {
      const name = getName(a.applicant_id).toLowerCase();
      const lic = getLicense(a.id);
      return a.application_number.toLowerCase().includes(q)
        || name.includes(q)
        || a.license_type.toLowerCase().includes(q)
        || (lic?.license_number || '').toLowerCase().includes(q);
    });
  }, [apps, search, profiles, licenses]);

  const totalPages = Math.ceil(filtered.length / PAGE_SIZE);
  const paged = filtered.slice(page * PAGE_SIZE, (page + 1) * PAGE_SIZE);

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader
          title="Approved Licensees"
          description="All approved pre-license applications with issued license numbers"
          actions={
            <Button
              data-rbac="licensee_management.export"
              variant="outline"
              size="sm"
              onClick={async () => {
                try {
                  await authorizedExport('licensee_management', 'export', { source: 'ApprovedLicensees' });
                  toast.success('Export recorded');
                } catch (err: any) {
                  toast.error(err?.message || 'Not authorized to export');
                }
              }}
            >
              <Download className="h-4 w-4 mr-2" />Export
            </Button>
          }
        />

        <Card>
          <CardContent className="pt-6">
            <div className="relative max-w-sm">
              <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
              <Input
                placeholder="Search by name, application #, license #..."
                className="pl-10"
                value={search}
                onChange={e => { setSearch(e.target.value); setPage(0); }}
              />
            </div>
          </CardContent>
        </Card>

        <Card>
          <CardContent className="p-0">
            {loading ? (
              <div className="flex items-center justify-center py-12">
                <Loader2 className="h-6 w-6 animate-spin text-muted-foreground" />
              </div>
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Application #</TableHead>
                    <TableHead>Entity Name</TableHead>
                    <TableHead>License Type</TableHead>
                    <TableHead>Licensee Number</TableHead>
                    <TableHead>License Status</TableHead>
                    <TableHead>Approval Date</TableHead>
                    <TableHead className="text-right">Actions</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {paged.length === 0 ? (
                    <TableRow>
                      <TableCell colSpan={7} className="text-center text-muted-foreground py-12">
                        No approved applications found.
                      </TableCell>
                    </TableRow>
                  ) : paged.map(app => {
                    const lic = getLicense(app.id);
                    const licensee = getLicensee(app.id);
                    const entityName = (app.data as any)?.entity_name
                      || (app.data as any)?.applicant_name
                      || getName(app.applicant_id);
                    return (
                      <TableRow key={app.id}>
                        <TableCell className="font-mono font-medium text-sm">{app.application_number}</TableCell>
                        <TableCell>{entityName}</TableCell>
                        <TableCell>{formatTaxonomyLabel(app.license_type)}</TableCell>
                        <TableCell>
                          {lic ? (
                            <div className="flex items-center gap-1.5">
                              <Shield className="h-3.5 w-3.5 text-primary" />
                              <span className="font-mono text-sm font-medium">{lic.license_number}</span>
                            </div>
                          ) : (
                            <span className="text-muted-foreground text-sm">Not generated</span>
                          )}
                        </TableCell>
                        <TableCell>
                          <LicenseStatusBadge status={lic?.status} />
                        </TableCell>
                        <TableCell className="text-sm text-muted-foreground">
                          {app.approved_at ? new Date(app.approved_at).toLocaleDateString() : '—'}
                        </TableCell>
                        <TableCell className="text-right">
                          <div className="flex items-center justify-end gap-1">
                            {!lic && !licensee ? (
                              <Button data-rbac="license_management.create"
                                variant="default"
                                size="sm"
                                disabled={generatingFor === app.id}
                                onClick={() => handleGenerateLicense(app.id)}
                              >
                                {generatingFor === app.id ? (
                                  <Loader2 className="h-4 w-4 mr-1 animate-spin" />
                                ) : (
                                  <RefreshCw className="h-4 w-4 mr-1" />
                                )}
                                Generate License
                              </Button>
                            ) : null}
                            <Button
                              variant="ghost"
                              size="sm"
                              onClick={() => licensee ? navigate(`/entities/${licensee.id}`) : navigate(`/applications/${app.id}`)}
                            >
                              <Eye className="h-4 w-4 mr-1" />View
                            </Button>
                          </div>
                        </TableCell>
                      </TableRow>
                    );
                  })}
                </TableBody>
              </Table>
            )}
          </CardContent>
        </Card>

        {totalPages > 1 && (
          <div className="flex items-center justify-between">
            <p className="text-sm text-muted-foreground">
              Showing {page * PAGE_SIZE + 1}–{Math.min((page + 1) * PAGE_SIZE, filtered.length)} of {filtered.length}
            </p>
            <div className="flex items-center gap-2">
              <Button variant="outline" size="sm" disabled={page === 0} onClick={() => setPage(p => p - 1)}>
                <ChevronLeft className="h-4 w-4" />
              </Button>
              <span className="text-sm font-medium">{page + 1} / {totalPages}</span>
              <Button variant="outline" size="sm" disabled={page >= totalPages - 1} onClick={() => setPage(p => p + 1)}>
                <ChevronRight className="h-4 w-4" />
              </Button>
            </div>
          </div>
        )}
      </div>
    </DashboardLayout>
  );
}
