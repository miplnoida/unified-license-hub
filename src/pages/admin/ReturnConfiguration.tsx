import { useState, useEffect } from 'react';
import { WorkingRegulatorBar } from '@/components/layout/WorkingRegulatorBar';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Switch } from '@/components/ui/switch';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from '@/components/ui/dialog';
import { supabase } from '@/integrations/supabase/client';
import { authorizedAction } from '@/lib/rbac/authorizedAction';
import { useSectors, useSubSectors } from '@/hooks/useMasterConfig';
import { useRegulator } from '@/contexts/RegulatorContext';
import { toast } from 'sonner';
import { configRetire, configSave } from '@/lib/configWriter';
import { PlusCircle, Pencil, Trash2, Loader2 } from 'lucide-react';

interface ReturnConfig {
  id: string;
  name: string;
  regulator_id: string | null;
  form_id: string | null;
  sector_id: string | null;
  sub_sector_id: string | null;
  frequency: string;
  due_day: number;
  is_active: boolean;
  created_at: string;
}

export default function ReturnConfiguration() {
  const { activeRegulatorId } = useRegulator();
  const [configs, setConfigs] = useState<ReturnConfig[]>([]);
  const [loading, setLoading] = useState(true);
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<ReturnConfig | null>(null);
  const [saving, setSaving] = useState(false);

  const [name, setName] = useState('');
  const [frequency, setFrequency] = useState('monthly');
  const [dueDay, setDueDay] = useState('15');
  const [sectorId, setSectorId] = useState('');
  const [subSectorId, setSubSectorId] = useState('');
  const [isActive, setIsActive] = useState(true);

  const { data: sectors = [] } = useSectors(activeRegulatorId);
  const { data: subSectors = [] } = useSubSectors(activeRegulatorId);

  const loadConfigs = async () => {
    setLoading(true);
    let query = supabase.from('return_configurations' as any).select('*').order('created_at', { ascending: false });
    if (activeRegulatorId) query = query.eq('regulator_id', activeRegulatorId);
    const { data, error } = await query;
    if (!error) setConfigs((data || []) as any);
    setLoading(false);
  };

  useEffect(() => { loadConfigs(); }, [activeRegulatorId]);

  const resetForm = () => { setName(''); setFrequency('monthly'); setDueDay('15'); setSectorId(''); setSubSectorId(''); setIsActive(true); setEditing(null); };

  const openEdit = (c: ReturnConfig) => {
    setEditing(c); setName(c.name); setFrequency(c.frequency); setDueDay(String(c.due_day));
    setSectorId(c.sector_id || ''); setSubSectorId(c.sub_sector_id || ''); setIsActive(c.is_active);
    setDialogOpen(true);
  };

  const handleSave = async () => {
    if (!name.trim()) { toast.error('Name is required'); return; }
    setSaving(true);
    try {
      await authorizedAction('returns_management', 'manage_config', { config_id: editing?.id ?? null, name: name.trim() });
    } catch (e: any) { toast.error(e?.message ?? 'Not authorized'); setSaving(false); return; }
    const payload: any = {
      name: name.trim(), frequency, due_day: parseInt(dueDay),
      sector_id: sectorId || null, sub_sector_id: subSectorId || null, is_active: isActive,
      regulator_id: activeRegulatorId || null,
    };
    // GAP-F1-03: governed configuration writer (returns_management + audit).
    try {
      await configSave('return_configurations', payload, {
        id: editing?.id ?? null,
        entityLabel: 'return configuration',
      });
      toast.success(editing ? 'Configuration updated' : 'Configuration created');
    } catch (error: any) {
      toast.error(error?.message ?? 'Could not save configuration');
      setSaving(false);
      return;
    }
    setSaving(false); setDialogOpen(false); resetForm(); loadConfigs();
  };

  const handleDelete = async (id: string) => {
    try {
      await authorizedAction('returns_management', 'manage_config', { config_id: id, action: 'delete' });
    } catch (e: any) { toast.error(e?.message ?? 'Not authorized'); return; }
    // Return configurations are referenced by filed returns — retire, never delete.
    try {
      await configRetire('return_configurations', id, { entityLabel: 'return configuration' });
    } catch (error: any) {
      toast.error(error?.message ?? 'Could not retire configuration');
      return;
    }
    toast.success('Configuration retired'); loadConfigs();
  };

  const getSectorName = (id: string | null) => sectors.find(s => s.id === id)?.name || '—';

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <WorkingRegulatorBar module="returns_management" />
        <PageHeader
          title="Return Configuration"
          description="Configure compliance return schedules scoped to the active regulator."
          actions={
            <Dialog open={dialogOpen} onOpenChange={v => { setDialogOpen(v); if (!v) resetForm(); }}>
              <DialogTrigger asChild><Button data-rbac="returns_management.manage_config"><PlusCircle className="h-4 w-4 mr-2" />Add Configuration</Button></DialogTrigger>
              <DialogContent>
                <DialogHeader><DialogTitle>{editing ? 'Edit' : 'New'} Return Configuration</DialogTitle></DialogHeader>
                <div className="space-y-4">
                  <div className="space-y-2"><Label>Name *</Label><Input value={name} onChange={e => setName(e.target.value)} placeholder="e.g. Monthly Financial Return" /></div>
                  <div className="grid grid-cols-2 gap-4">
                    <div className="space-y-2">
                      <Label>Frequency</Label>
                      <Select value={frequency} onValueChange={setFrequency}>
                        <SelectTrigger><SelectValue /></SelectTrigger>
                        <SelectContent>
                          <SelectItem value="monthly">Monthly</SelectItem>
                          <SelectItem value="quarterly">Quarterly</SelectItem>
                          <SelectItem value="yearly">Yearly</SelectItem>
                        </SelectContent>
                      </Select>
                    </div>
                    <div className="space-y-2"><Label>Due Day</Label><Input type="number" min="1" max="28" value={dueDay} onChange={e => setDueDay(e.target.value)} /></div>
                  </div>
                  <div className="grid grid-cols-2 gap-4">
                    <div className="space-y-2">
                      <Label>Sector</Label>
                      <Select value={sectorId} onValueChange={v => { setSectorId(v); setSubSectorId(''); }}>
                        <SelectTrigger><SelectValue placeholder="All" /></SelectTrigger>
                        <SelectContent>{sectors.map(s => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}</SelectContent>
                      </Select>
                    </div>
                    <div className="space-y-2">
                      <Label>Sub-Sector</Label>
                      <Select value={subSectorId} onValueChange={setSubSectorId} disabled={!sectorId}>
                        <SelectTrigger><SelectValue placeholder="All" /></SelectTrigger>
                        <SelectContent>{subSectors.filter(s => s.sector_id === sectorId).map(s => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}</SelectContent>
                      </Select>
                    </div>
                  </div>
                  <div className="flex items-center gap-2"><Switch checked={isActive} onCheckedChange={setIsActive} /><Label>Active</Label></div>
                  <Button onClick={handleSave} disabled={saving} className="w-full">{saving ? 'Saving...' : editing ? 'Update' : 'Create'}</Button>
                </div>
              </DialogContent>
            </Dialog>
          }
        />

        <Card>
          <CardContent className="p-0">
            {loading ? (
              <div className="flex items-center justify-center py-12"><Loader2 className="h-6 w-6 animate-spin text-muted-foreground" /></div>
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Name</TableHead>
                    <TableHead>Frequency</TableHead>
                    <TableHead>Due Day</TableHead>
                    <TableHead>Sector</TableHead>
                    <TableHead>Status</TableHead>
                    <TableHead className="text-right">Actions</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {configs.length === 0 ? (
                    <TableRow><TableCell colSpan={6} className="text-center py-8 text-muted-foreground">No configurations</TableCell></TableRow>
                  ) : configs.map(c => (
                    <TableRow key={c.id}>
                      <TableCell className="font-medium">{c.name}</TableCell>
                      <TableCell className="capitalize">{c.frequency}</TableCell>
                      <TableCell>Day {c.due_day}</TableCell>
                      <TableCell className="text-sm text-muted-foreground">{getSectorName(c.sector_id)}</TableCell>
                      <TableCell><Badge variant={c.is_active ? 'default' : 'secondary'}>{c.is_active ? 'Active' : 'Inactive'}</Badge></TableCell>
                      <TableCell className="text-right">
                        <Button variant="ghost" size="icon" onClick={() => openEdit(c)}><Pencil className="h-4 w-4" /></Button>
                        <Button variant="ghost" size="icon" className="text-destructive" onClick={() => handleDelete(c.id)}><Trash2 className="h-4 w-4" /></Button>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}
          </CardContent>
        </Card>
      </div>
    </DashboardLayout>
  );
}
