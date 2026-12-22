import { useMemo, useState, useEffect, useRef } from 'react';
import { Card, CardContent } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Input } from '@/components/ui/input';
import { Switch } from '@/components/ui/switch';
import { Skeleton } from '@/components/ui/skeleton';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription } from '@/components/ui/dialog';
import {
  AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent,
  AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle,
} from '@/components/ui/alert-dialog';
import { Mail, Trash2, Play, Search } from 'lucide-react';
import { useReportSchedules } from '../hooks/useReportSchedules';
import { useReports } from '../hooks/useReports';
import type { ExportFormat, ScheduleFrequency } from '../types';
import { useToast } from '@/hooks/use-toast';
import { runScheduleNow } from '../services/reportService';
import type { ReportDefinition } from '../types';
import { useReportOptions, useReportDefinitions } from '../hooks/useReportMetadata';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { useAuth } from '@/contexts/AuthContext';
import { formatDateOnly } from '@/lib/datetime';
import { parseRecipients, SCHEDULE_STATUS_LABEL } from '../lib/scheduleErrors';

interface Props {
  scheduleDialogOpen: boolean;
  setScheduleDialogOpen: (o: boolean) => void;
  prefillReportId?: string | null;
  prefillDefinition?: ReportDefinition | null;
}

export function ReportSchedules({ scheduleDialogOpen, setScheduleDialogOpen, prefillReportId, prefillDefinition }: Props) {
  const { toast } = useToast();
  const { data, isLoading, create, update, remove, invalidate } = useReportSchedules();
  const { data: reports } = useReports();
  const { data: definitions = [] } = useReportDefinitions();
  const { data: frequencies = [] } = useReportOptions('schedule_frequency');
  const { data: exportFormats = [] } = useReportOptions('export_format');
  const [search, setSearch] = useState('');
  const [confirmId, setConfirmId] = useState<string | null>(null);
  const [runningId, setRunningId] = useState<string | null>(null);
  const { user } = useAuth();
  const { hasPermission } = useUserDynamicPermissions();
  // The buttons follow the rights the server checks: create to hold a schedule; create and export to run one.
  const canManage = hasPermission('report_management', 'create');
  const canRun = canManage && hasPermission('report_management', 'export');
  const autoRan = useRef<Set<string>>(new Set());

  const [form, setForm] = useState({
    reportId: prefillReportId || '',
    frequency: 'weekly' as ScheduleFrequency,
    recipients: '',
    exportFormat: 'xlsx' as ExportFormat,
  });

  useEffect(() => {
    if (prefillReportId) setForm((f) => ({ ...f, reportId: prefillReportId }));
    if (prefillDefinition) setForm((f) => ({ ...f, reportId: `slug:${prefillDefinition.id}` }));
  }, [prefillReportId, prefillDefinition]);

  const filtered = useMemo(() => {
    if (!data) return [];
    const q = search.toLowerCase();
    return q ? data.filter((s) => (s.reportName || '').toLowerCase().includes(q) || s.frequency.includes(q)) : data;
  }, [data, search]);

  const handleCreate = () => {
    const { recipients, invalid } = parseRecipients(form.recipients);
    if (!form.reportId) return toast({ title: 'Select a report', variant: 'destructive' });
    if (!recipients.length) return toast({ title: 'Add at least one recipient', variant: 'destructive' });
    if (invalid) return toast({ title: 'Check the recipients', description: `${invalid} is not a valid email address.`, variant: 'destructive' });

    let payload: Parameters<typeof create.mutate>[0];
    if (form.reportId.startsWith('slug:')) {
      const slug = form.reportId.slice(5);
      const def = (prefillDefinition && prefillDefinition.id === slug)
        ? prefillDefinition
        : definitions.find((d) => d.id === slug);
      if (!def) return toast({ title: 'Report not found', variant: 'destructive' });
      payload = {
        reportId: null,
        reportSlug: def.id,
        reportName: def.name,
        source: def.source,
        filters: {},
        selectedColumns: def.defaultColumns,
        groupBy: def.defaultGroupBy,
        frequency: form.frequency,
        recipients,
        exportFormat: form.exportFormat,
      };
    } else {
      const report = (reports || []).find((r) => r.id === form.reportId);
      payload = {
        reportId: form.reportId,
        reportName: report?.name || 'Report',
        reportSlug: report?.slug,
        source: report?.source,
        filters: report?.filters,
        selectedColumns: report?.selectedColumns,
        groupBy: report?.groupBy,
        sortBy: report?.sortBy,
        sortDir: report?.sortDir,
        frequency: form.frequency,
        recipients,
        exportFormat: form.exportFormat,
      };
    }
    create.mutate(payload, {
      onSuccess: () => {
        toast({ title: 'Schedule created' });
        setScheduleDialogOpen(false);
        setForm({ reportId: '', frequency: 'weekly', recipients: '', exportFormat: 'xlsx' });
      },
      onError: (e: any) => toast({ title: 'Schedule not created', description: e?.message, variant: 'destructive' }),
    });
  };

  const handleRunNow = async (id: string) => {
    setRunningId(id);
    try {
      const result = await runScheduleNow(id);
      toast({
        title: 'Report generated',
        description: `${result.rows ?? 0} rows, read with your own access. Find it under History.`,
      });
    } catch (e: any) {
      toast({ title: 'Run failed', description: e?.message, variant: 'destructive' });
    } finally {
      invalidate();
      setRunningId(null);
    }
  };

  // A due schedule is generated here, with the owner's own signed-in access —
  // the timed job only marks it due and never reads report data itself.
  useEffect(() => {
    if (!data || !canRun || !user?.id) return;
    const due = data.filter((s) => s.isActive && s.createdBy === user.id && s.nextRunAt
      && new Date(s.nextRunAt).getTime() <= Date.now() && !autoRan.current.has(s.id));
    if (!due.length) return;
    due.forEach((s) => autoRan.current.add(s.id));
    (async () => {
      let done = 0;
      for (const s of due) {
        try { await runScheduleNow(s.id); done += 1; } catch { /* the schedule row shows the reason */ }
      }
      invalidate();
      if (done) toast({ title: `${done} due scheduled report${done === 1 ? '' : 's'} generated`, description: 'Find them under History.' });
    })();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [data, canRun, user?.id]);

  if (isLoading) {
    return <div className="space-y-3">{Array.from({ length: 4 }).map((_, i) => <Skeleton key={i} className="h-20" />)}</div>;
  }

  return (
    <div className="space-y-4">
      <div className="relative max-w-md">
        <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
        <Input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Search schedules..." className="pl-9" />
      </div>

      {filtered.length === 0 ? (
        <Card><CardContent className="py-12 text-center text-muted-foreground">
          <Mail className="h-12 w-12 mx-auto mb-3 opacity-50" />
          <p>{canManage ? 'No scheduled reports. Click "Schedule Report" to set one up.' : 'No scheduled reports. Scheduling needs the report Create permission.'}</p>
        </CardContent></Card>
      ) : (
        <div className="space-y-3">
          {filtered.map((s) => (
            <Card key={s.id}>
              <CardContent className="py-4">
                <div className="flex flex-wrap items-center justify-between gap-3">
                  <div className="min-w-0">
                    <p className="font-medium text-foreground truncate">{s.reportName || 'Unknown Report'}</p>
                    <p className="text-sm text-muted-foreground">
                      {s.frequency} · {s.exportFormat.toUpperCase()} · {s.recipients.length} recipient{s.recipients.length === 1 ? '' : 's'}
                      {s.nextRunAt && ` · Next: ${formatDateOnly(s.nextRunAt)}`}
                      {s.lastRunAt && ` · Last: ${formatDateOnly(s.lastRunAt)}`}
                    </p>
                    {s.lastStatus && (
                      <Badge variant={s.lastStatus === 'completed' ? 'default' : (s.lastStatus === 'failed' || s.lastStatus === 'skipped_owner_not_permitted') ? 'destructive' : 'outline'} className="mt-1 text-[10px]">
                        {SCHEDULE_STATUS_LABEL[s.lastStatus] ?? s.lastStatus.replace(/_/g, ' ')}
                      </Badge>
                    )}
                    {s.lastError && <p className="mt-1 text-xs text-destructive">{s.lastError}</p>}
                  </div>
                  <div className="flex items-center gap-3">
                    <Badge variant={s.isActive ? 'default' : 'outline'}>{s.isActive ? 'Active' : 'Paused'}</Badge>
                    {canManage && (
                      <Switch aria-label={`${s.isActive ? 'Pause' : 'Resume'} ${s.reportName || 'schedule'}`} checked={s.isActive} onCheckedChange={(checked) =>
                        update.mutate({ id: s.id, patch: { isActive: checked } }, {
                          onError: (e: any) => toast({ title: 'Schedule not changed', description: e?.message, variant: 'destructive' }),
                        })
                      } />
                    )}
                    {canRun && s.createdBy === user?.id && (
                      <Button data-rbac="report_management.export" size="sm" variant="outline" disabled={runningId === s.id || !s.isActive} onClick={() => handleRunNow(s.id)}>
                        <Play className={`h-3 w-3 mr-1 ${runningId === s.id ? 'animate-spin' : ''}`} />
                        {runningId === s.id ? 'Running…' : 'Run Now'}
                      </Button>
                    )}
                    {canManage && (
                      <Button data-rbac="report_management.create" size="sm" variant="ghost" aria-label={`Delete ${s.reportName || 'schedule'}`} onClick={() => setConfirmId(s.id)}><Trash2 className="h-3 w-3" /></Button>
                    )}
                  </div>
                </div>
              </CardContent>
            </Card>
          ))}
        </div>
      )}

      <Dialog open={scheduleDialogOpen} onOpenChange={setScheduleDialogOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Schedule a Report</DialogTitle>
            <DialogDescription>The report is generated with your own access each time it falls due.</DialogDescription>
          </DialogHeader>
          <div className="space-y-4">
            <div className="space-y-2">
              <Label>Report</Label>
              <Select value={form.reportId || 'none'} onValueChange={(v) => setForm((f) => ({ ...f, reportId: v === 'none' ? '' : v }))}>
                <SelectTrigger><SelectValue placeholder="Select a report..." /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Select a report...</SelectItem>
                  {definitions.length > 0 && (
                    <>
                      {definitions.map((d) => (
                        <SelectItem key={`slug-${d.id}`} value={`slug:${d.id}`}>{d.name} (predefined)</SelectItem>
                      ))}
                    </>
                  )}
                  {(reports || []).filter((r) => r.status === 'ready').map((r) => (
                    <SelectItem key={r.id} value={r.id}>{r.name}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label>Frequency</Label>
              <Select value={form.frequency} onValueChange={(v) => setForm((f) => ({ ...f, frequency: v as ScheduleFrequency }))}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  {frequencies.map((f) => <SelectItem key={f.value} value={f.value}>{f.label}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label htmlFor="schedule-recipients">Recipients (comma-separated) <span className="text-destructive">*</span></Label>
              <Input id="schedule-recipients" value={form.recipients} onChange={(e) => setForm((f) => ({ ...f, recipients: e.target.value }))} placeholder="officer@regulator.gov, analyst@regulator.gov" />
            </div>
            <div className="space-y-2">
              <Label>Export Format</Label>
              <Select value={form.exportFormat} onValueChange={(v) => setForm((f) => ({ ...f, exportFormat: v as ExportFormat }))}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  {exportFormats.map((f) => <SelectItem key={f.value} value={f.value}>{f.label}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <Button className="w-full" onClick={handleCreate} disabled={create.isPending}>
              <Mail className="h-4 w-4 mr-2" />{create.isPending ? 'Creating…' : 'Create Schedule'}
            </Button>
            <p className="text-xs text-muted-foreground">
              Recipients must be active staff with report access. They receive a notice with the record count only;
              the report itself stays in your History. A due report is generated the next time you open this page.
            </p>
          </div>
        </DialogContent>
      </Dialog>

      <AlertDialog open={confirmId !== null} onOpenChange={(o) => !o && setConfirmId(null)}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Delete this schedule?</AlertDialogTitle>
            <AlertDialogDescription>The recurring delivery will be stopped.</AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>Cancel</AlertDialogCancel>
            <AlertDialogAction onClick={() => {
              if (confirmId) remove.mutate(confirmId, {
                onSuccess: () => toast({ title: 'Schedule deleted' }),
                onError: (e: any) => toast({ title: 'Failed', description: e?.message, variant: 'destructive' }),
              });
              setConfirmId(null);
            }}>Delete</AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  );
}
