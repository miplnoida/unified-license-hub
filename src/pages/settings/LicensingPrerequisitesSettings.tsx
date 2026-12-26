import { useMemo, useState } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import Swal from 'sweetalert2';
import { toast } from 'sonner';
import { ClipboardCheck, Loader2, Pencil, Plus, Archive } from 'lucide-react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { WorkingRegulatorBar } from '@/components/layout/WorkingRegulatorBar';
import { PageHeader } from '@/components/shared/PageHeader';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import {
  Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle,
} from '@/components/ui/dialog';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Textarea } from '@/components/ui/textarea';
import { supabase } from '@/integrations/supabase/client';
import { useRegulator } from '@/contexts/RegulatorContext';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { configRetire, configSave } from '@/lib/configWriter';
import { formatDateOnly } from '@/lib/datetime';
import {
  APPLICABILITY_LABELS, EMPTY_PREREQUISITE_DRAFT, PREREQUISITE_KEYS, PREREQUISITE_LABELS,
  applicabilityLabel, prerequisiteDraftProblem, prerequisiteLabel, prerequisitePayload, prerequisiteScopeLabel,
  type PrerequisiteApplicability, type PrerequisiteDraft, type PrerequisiteKey, type PrerequisiteRow,
} from '@/lib/licensingPrerequisites';

const NONE = 'none';
const ENTITY = 'licence prerequisite setting';

interface Named { id: string; name: string; sector_id?: string | null; sub_sector_id?: string | null }

const byId = (rows: Named[]) => Object.fromEntries(rows.map((r) => [r.id, r.name]));

function Required() {
  return <span className="text-destructive" aria-hidden> *</span>;
}

/**
 * Settings → Licence prerequisites. Super Administrators state, per regulator and
 * optionally per sector, sub-sector, category or post-licence service, whether a prerequisite
 * must be met before a licence decision. Reads follow the staff read rule; every save and
 * retirement goes through the governed configuration commands, which check the right and keep
 * the change history.
 */
export default function LicensingPrerequisitesSettings() {
  const { activeRegulatorId, activeRegulator } = useRegulator();
  // The server lets only a Super Administrator change these settings.
  const { isBypassRole: canEdit } = useUserDynamicPermissions();
  const queryClient = useQueryClient();

  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<PrerequisiteRow | null>(null);
  const [draft, setDraft] = useState<PrerequisiteDraft>(EMPTY_PREREQUISITE_DRAFT);
  const [problem, setProblem] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  const rowsQuery = useQuery({
    queryKey: ['licensing-prerequisites', activeRegulatorId],
    enabled: !!activeRegulatorId,
    queryFn: async () => {
      const { data, error } = await supabase
        .from('licensing_gate_configs' as never)
        .select('id, gate_key, applicability, regulator_id, sector_id, sub_sector_id, category_id, service_id, license_type, notes, is_active, retired_at, updated_at')
        .eq('regulator_id', activeRegulatorId as string)
        .order('gate_key')
        .order('updated_at', { ascending: false });
      if (error) throw error;
      return (data || []) as unknown as PrerequisiteRow[];
    },
  });

  const taxonomyQuery = useQuery({
    queryKey: ['licensing-prerequisites-taxonomy'],
    queryFn: async () => {
      const [sectors, subSectors, categories, services] = await Promise.all([
        supabase.from('sectors').select('id, name').order('name'),
        supabase.from('sub_sectors').select('id, name, sector_id').order('name'),
        supabase.from('categories').select('id, name, sub_sector_id').order('name'),
        supabase.from('services').select('id, name, sector_id, sub_sector_id').order('name'),
      ]);
      const failed = [sectors, subSectors, categories, services].find((r) => r.error);
      if (failed?.error) throw failed.error;
      return {
        sectors: (sectors.data || []) as Named[],
        subSectors: (subSectors.data || []) as Named[],
        categories: (categories.data || []) as Named[],
        services: (services.data || []) as Named[],
      };
    },
  });

  const taxonomy = taxonomyQuery.data;
  const names = useMemo(() => ({
    sectors: byId(taxonomy?.sectors || []),
    subSectors: byId(taxonomy?.subSectors || []),
    categories: byId(taxonomy?.categories || []),
    services: byId(taxonomy?.services || []),
  }), [taxonomy]);

  const rows = rowsQuery.data || [];
  const current = rows.filter((r) => !r.retired_at);
  const retired = rows.filter((r) => !!r.retired_at);

  const subSectorOptions = (taxonomy?.subSectors || []).filter((s) => s.sector_id === draft.sectorId);
  const categoryOptions = (taxonomy?.categories || []).filter((c) => c.sub_sector_id === draft.subSectorId);
  const serviceOptions = (taxonomy?.services || []).filter((s) =>
    !!draft.sectorId && s.sector_id === draft.sectorId && (!draft.subSectorId || !s.sub_sector_id || s.sub_sector_id === draft.subSectorId));

  const openNew = () => {
    setEditing(null);
    setDraft(EMPTY_PREREQUISITE_DRAFT);
    setProblem(null);
    setDialogOpen(true);
  };

  const openEdit = (row: PrerequisiteRow) => {
    setEditing(row);
    setDraft({
      gateKey: row.gate_key as PrerequisiteKey,
      applicability: row.applicability as PrerequisiteApplicability,
      sectorId: row.sector_id,
      subSectorId: row.sub_sector_id,
      categoryId: row.category_id,
      serviceId: row.service_id,
      notes: row.notes || '',
      reason: '',
    });
    setProblem(null);
    setDialogOpen(true);
  };

  const refresh = () => queryClient.invalidateQueries({ queryKey: ['licensing-prerequisites'] });

  const save = async () => {
    const found = prerequisiteDraftProblem(draft, rows, activeRegulatorId, editing?.id);
    setProblem(found);
    if (found || !activeRegulatorId) return;
    setSaving(true);
    try {
      await configSave('licensing_gate_configs', prerequisitePayload(draft, activeRegulatorId), {
        id: editing?.id ?? null, reason: draft.reason.trim(), entityLabel: ENTITY,
      });
      toast.success(editing ? 'Setting updated' : 'Setting added');
      setDialogOpen(false);
      await refresh();
    } catch (error) {
      setProblem(error instanceof Error ? error.message : 'The setting could not be saved.');
    } finally {
      setSaving(false);
    }
  };

  const retire = async (row: PrerequisiteRow) => {
    const result = await Swal.fire({
      title: 'Retire this setting?',
      text: `${prerequisiteLabel(row.gate_key)} — ${prerequisiteScopeLabel(row, names)}. Applications in this scope will fall back to the next wider setting, or need a new one before final approval.`,
      icon: 'warning',
      input: 'text',
      inputLabel: 'Reason',
      inputPlaceholder: 'Why is this setting being retired?',
      inputValidator: (value) => (value && value.trim().length >= 5 ? null : 'Give a reason of at least 5 characters.'),
      showCancelButton: true,
      confirmButtonText: 'Yes, retire',
      cancelButtonText: 'Keep setting',
      confirmButtonColor: '#dc2626',
      reverseButtons: true,
      focusCancel: true,
    });
    if (!result.isConfirmed) return;
    try {
      await configRetire('licensing_gate_configs', row.id, { reason: String(result.value || '').trim(), entityLabel: ENTITY });
      toast.success('Setting retired');
      await refresh();
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'The setting could not be retired.');
    }
  };

  const set = (patch: Partial<PrerequisiteDraft>) => { setDraft((prev) => ({ ...prev, ...patch })); setProblem(null); };

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <WorkingRegulatorBar module="settings" />
        <PageHeader
          title="Licence Prerequisites"
          description="State whether a fee, a Fit & Proper check, forms, licence conditions or an inspection must be in place before a licence decision."
          backHref="/settings"
          backLabel="Settings"
          actions={canEdit ? (
            <Button onClick={openNew} disabled={!activeRegulatorId}>
              <Plus className="h-4 w-4 mr-2" />Add setting
            </Button>
          ) : undefined}
        />

        <Card>
          <CardHeader>
            <CardTitle className="flex items-center gap-2 text-base">
              <ClipboardCheck className="h-5 w-5 text-primary" />
              Settings in force{activeRegulator?.name ? ` — ${activeRegulator.name}` : ''}
            </CardTitle>
            <CardDescription>
              The most specific setting wins: service, then category, sub-sector, sector, then the regulator-wide setting.
              Where nothing is set, an assessed fee still has to be verified by Finance, and the other prerequisites show as
              “configuration required” at final approval.
            </CardDescription>
          </CardHeader>
          <CardContent>
            {!activeRegulatorId ? (
              <p className="text-sm text-muted-foreground">Choose a working regulator to see its settings.</p>
            ) : rowsQuery.isLoading ? (
              <p role="status" className="text-sm text-muted-foreground flex items-center gap-2"><Loader2 className="h-4 w-4 animate-spin" />Loading settings…</p>
            ) : rowsQuery.isError ? (
              <p role="alert" className="text-sm text-destructive">The settings could not be loaded. Please refresh and try again.</p>
            ) : current.length === 0 ? (
              <p className="text-sm text-muted-foreground">No prerequisite settings have been recorded for this regulator yet.</p>
            ) : (
              <div className="overflow-x-auto">
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Prerequisite</TableHead>
                      <TableHead>Applies</TableHead>
                      <TableHead>Scope</TableHead>
                      <TableHead>Notes</TableHead>
                      <TableHead>Last changed</TableHead>
                      {canEdit && <TableHead className="text-right">Actions</TableHead>}
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {current.map((row) => (
                      <TableRow key={row.id}>
                        <TableCell className="font-medium">{prerequisiteLabel(row.gate_key)}</TableCell>
                        <TableCell>
                          <Badge variant={row.applicability === 'REQUIRED' ? 'default' : 'secondary'}>{applicabilityLabel(row.applicability)}</Badge>
                        </TableCell>
                        <TableCell>{prerequisiteScopeLabel(row, names)}</TableCell>
                        <TableCell className="max-w-xs text-sm text-muted-foreground">{row.notes || '—'}</TableCell>
                        <TableCell className="whitespace-nowrap">{row.updated_at ? formatDateOnly(row.updated_at) : '—'}</TableCell>
                        {canEdit && (
                          <TableCell className="text-right whitespace-nowrap">
                            <Button variant="ghost" size="sm" onClick={() => openEdit(row)} aria-label={`Edit ${prerequisiteLabel(row.gate_key)} setting`}>
                              <Pencil className="h-4 w-4 mr-1" />Edit
                            </Button>
                            <Button variant="ghost" size="sm" onClick={() => void retire(row)} aria-label={`Retire ${prerequisiteLabel(row.gate_key)} setting`}>
                              <Archive className="h-4 w-4 mr-1" />Retire
                            </Button>
                          </TableCell>
                        )}
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </div>
            )}
          </CardContent>
        </Card>

        {retired.length > 0 && (
          <Card>
            <CardHeader>
              <CardTitle className="text-base">Retired settings</CardTitle>
              <CardDescription>Kept for the record; they no longer affect any application.</CardDescription>
            </CardHeader>
            <CardContent>
              <ul className="space-y-1 text-sm text-muted-foreground">
                {retired.map((row) => (
                  <li key={row.id}>
                    {prerequisiteLabel(row.gate_key)} · {applicabilityLabel(row.applicability)} · {prerequisiteScopeLabel(row, names)}
                    {row.retired_at ? ` · retired ${formatDateOnly(row.retired_at)}` : ''}
                  </li>
                ))}
              </ul>
            </CardContent>
          </Card>
        )}
      </div>

      <Dialog open={dialogOpen} onOpenChange={(open) => { if (!saving) setDialogOpen(open); }}>
        <DialogContent className="max-w-xl">
          <DialogHeader>
            <DialogTitle>{editing ? 'Edit prerequisite setting' : 'Add prerequisite setting'}</DialogTitle>
            <DialogDescription>
              Applies to {activeRegulator?.name || 'the working regulator'}. Leave the sector blank for a regulator-wide setting.
            </DialogDescription>
          </DialogHeader>

          <div className="grid gap-4 sm:grid-cols-2">
            <div className="space-y-2">
              <Label htmlFor="prereq-key">Prerequisite<Required /></Label>
              <Select value={draft.gateKey || NONE} onValueChange={(v) => set({ gateKey: v === NONE ? '' : (v as PrerequisiteKey) })} disabled={!!editing}>
                <SelectTrigger id="prereq-key" aria-required="true"><SelectValue placeholder="Select prerequisite" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={NONE}>Select prerequisite</SelectItem>
                  {PREREQUISITE_KEYS.map((key) => <SelectItem key={key} value={key}>{PREREQUISITE_LABELS[key]}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label htmlFor="prereq-applies">Applies<Required /></Label>
              <Select value={draft.applicability || NONE} onValueChange={(v) => set({ applicability: v === NONE ? '' : (v as PrerequisiteApplicability) })}>
                <SelectTrigger id="prereq-applies" aria-required="true"><SelectValue placeholder="Select an answer" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={NONE}>Select an answer</SelectItem>
                  {(Object.keys(APPLICABILITY_LABELS) as PrerequisiteApplicability[]).map((value) => (
                    <SelectItem key={value} value={value}>{APPLICABILITY_LABELS[value]}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label htmlFor="prereq-sector">Sector</Label>
              <Select value={draft.sectorId || NONE} onValueChange={(v) => set({ sectorId: v === NONE ? null : v, subSectorId: null, categoryId: null, serviceId: null })} disabled={!!editing}>
                <SelectTrigger id="prereq-sector"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={NONE}>All sectors</SelectItem>
                  {(taxonomy?.sectors || []).map((s) => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label htmlFor="prereq-sub-sector">Sub-sector</Label>
              <Select value={draft.subSectorId || NONE} onValueChange={(v) => set({ subSectorId: v === NONE ? null : v, categoryId: null })} disabled={!!editing || !draft.sectorId}>
                <SelectTrigger id="prereq-sub-sector"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={NONE}>All sub-sectors</SelectItem>
                  {subSectorOptions.map((s) => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label htmlFor="prereq-category">Category</Label>
              <Select value={draft.categoryId || NONE} onValueChange={(v) => set({ categoryId: v === NONE ? null : v })} disabled={!!editing || !draft.subSectorId}>
                <SelectTrigger id="prereq-category"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={NONE}>All categories</SelectItem>
                  {categoryOptions.map((c) => <SelectItem key={c.id} value={c.id}>{c.name}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label htmlFor="prereq-service">Post-licence service</Label>
              <Select value={draft.serviceId || NONE} onValueChange={(v) => set({ serviceId: v === NONE ? null : v })} disabled={!!editing || !draft.sectorId}>
                <SelectTrigger id="prereq-service"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={NONE}>New licences and all services</SelectItem>
                  {serviceOptions.map((s) => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2 sm:col-span-2">
              <Label htmlFor="prereq-notes">Notes</Label>
              <Textarea id="prereq-notes" rows={2} value={draft.notes} onChange={(e) => set({ notes: e.target.value })} placeholder="Basis for this setting, for example the regulation or Board decision" />
            </div>
            <div className="space-y-2 sm:col-span-2">
              <Label htmlFor="prereq-reason">Reason for this change<Required /></Label>
              <Textarea id="prereq-reason" rows={2} aria-required="true" aria-invalid={!!problem && /reason/i.test(problem)} value={draft.reason} onChange={(e) => set({ reason: e.target.value })} placeholder="Recorded in the configuration change history" />
            </div>
          </div>

          {problem && <p role="alert" className="text-sm text-destructive">{problem}</p>}

          <DialogFooter>
            <Button variant="outline" onClick={() => setDialogOpen(false)} disabled={saving}>Cancel</Button>
            <Button onClick={() => void save()} disabled={saving}>
              {saving && <Loader2 className="h-4 w-4 mr-2 animate-spin" />}
              {editing ? 'Save changes' : 'Add setting'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </DashboardLayout>
  );
}
