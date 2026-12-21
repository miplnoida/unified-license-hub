/**
 * Configuration of the components a financial assessment is rated on
 * (code, label, weight, sector). Saves go through the governed routine
 * `prudential_assessment_component_save`, which checks authority and values
 * and records the change; this screen only collects the values.
 */
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Switch } from '@/components/ui/switch';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Loader2, Pencil, Plus } from 'lucide-react';

const sb = supabase as any;
const ALL = 'all';
const empty = { id: undefined as string | undefined, code: '', label: '', description: '', weight: '', sort_order: '100', sector_id: ALL, is_active: true };

const cleanMessage = (m: string) =>
  m.replace(/^COMPONENT_(INVALID|DUPLICATE):\s*/, '').replace(/^./, (c) => c.toUpperCase());

export function RatingComponentsAdmin() {
  const qc = useQueryClient();
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState(empty);

  const { data: rows = [], isLoading, error } = useQuery({
    queryKey: ['prudential_assessment_components', 'admin'],
    queryFn: async () => {
      const { data, error } = await sb.from('prudential_assessment_components').select('*').order('sort_order').order('code');
      if (error) throw error;
      return (data ?? []) as any[];
    },
  });
  const { data: sectors = [] } = useQuery({
    queryKey: ['prudential_component_sectors'],
    queryFn: async () => {
      const { data, error } = await sb.from('sectors').select('id,name').order('name');
      if (error) throw error;
      return (data ?? []) as { id: string; name: string }[];
    },
  });
  const sectorName = (id?: string | null) => (id ? sectors.find((s) => s.id === id)?.name ?? 'Selected sector' : 'All sectors');

  const save = useMutation({
    mutationFn: async () => {
      const payload: Record<string, unknown> = {
        code: form.code.trim(),
        label: form.label.trim(),
        description: form.description.trim(),
        weight: form.weight === '' ? null : Number(form.weight),
        sort_order: form.sort_order === '' ? 100 : Number(form.sort_order),
        is_active: form.is_active,
      };
      if (!form.id) payload.sector_id = form.sector_id === ALL ? null : form.sector_id;
      const { error } = await sb.rpc('prudential_assessment_component_save', {
        _payload: payload,
        _component_id: form.id ?? null,
        _reason: form.id ? 'Rating component updated' : 'Rating component created',
      });
      if (error) throw error;
    },
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['prudential_assessment_components'] });
      toast.success('Rating component saved');
      setOpen(false);
      setForm(empty);
    },
    onError: (e: any) => toast.error(cleanMessage(String(e?.message || 'The rating component could not be saved'))),
  });

  const submit = () => {
    if (!form.code.trim() || !form.label.trim()) { toast.error('Code and label are required'); return; }
    if (form.weight === '' || Number(form.weight) <= 0 || Number(form.weight) > 100) {
      toast.error('The weight must be above 0 and no more than 100'); return;
    }
    save.mutate();
  };

  const totals = new Map<string, number>();
  rows.filter((r) => r.is_active).forEach((r) => totals.set(r.sector_id ?? ALL, (totals.get(r.sector_id ?? ALL) ?? 0) + Number(r.weight ?? 0)));

  return (
    <Card>
      <CardHeader className="flex flex-row items-start justify-between gap-4">
        <div>
          <CardTitle className="text-base">Assessment rating components</CardTitle>
          <CardDescription>
            The components each financial assessment is rated on. A sector's own set replaces the all-sectors set for
            institutions in that sector. Weights drive the component score shown on the assessment.
          </CardDescription>
        </div>
        <Button data-rbac="prudential_supervision.manage_config" size="sm" onClick={() => { setForm(empty); setOpen(true); }}>
          <Plus className="h-4 w-4 mr-2" />New rating component
        </Button>
      </CardHeader>
      <CardContent>
        <Table>
          <TableHeader><TableRow>
            <TableHead>Code</TableHead><TableHead>Label</TableHead><TableHead>Applies to</TableHead>
            <TableHead className="text-right">Weight</TableHead><TableHead className="text-right">Order</TableHead>
            <TableHead>Status</TableHead><TableHead />
          </TableRow></TableHeader>
          <TableBody>
            {rows.map((r) => (
              <TableRow key={r.id}>
                <TableCell><code>{r.code}</code></TableCell>
                <TableCell>{r.label}</TableCell>
                <TableCell>{sectorName(r.sector_id)}</TableCell>
                <TableCell className="text-right font-mono">{Number(r.weight ?? 0)}</TableCell>
                <TableCell className="text-right">{r.sort_order ?? '—'}</TableCell>
                <TableCell><Badge variant={r.is_active ? 'default' : 'outline'}>{r.is_active ? 'Active' : 'Inactive'}</Badge></TableCell>
                <TableCell className="text-right">
                  <Button data-rbac="prudential_supervision.manage_config" size="sm" variant="ghost" aria-label={`Edit ${r.label}`}
                    onClick={() => { setForm({ id: r.id, code: r.code, label: r.label, description: r.description ?? '', weight: String(r.weight ?? ''), sort_order: String(r.sort_order ?? 100), sector_id: r.sector_id ?? ALL, is_active: !!r.is_active }); setOpen(true); }}>
                    <Pencil className="h-4 w-4 mr-1" />Edit
                  </Button>
                </TableCell>
              </TableRow>
            ))}
            {isLoading && <TableRow><TableCell colSpan={7} className="text-center py-6 text-muted-foreground"><Loader2 className="h-4 w-4 mr-2 animate-spin inline" />Loading rating components…</TableCell></TableRow>}
            {!isLoading && error && <TableRow><TableCell colSpan={7} className="text-center py-6 text-destructive">Rating components could not be loaded.</TableCell></TableRow>}
            {!isLoading && !error && rows.length === 0 && <TableRow><TableCell colSpan={7} className="text-center py-6 text-muted-foreground">No rating components configured yet.</TableCell></TableRow>}
          </TableBody>
        </Table>
        {totals.size > 0 && (
          <p className="text-xs text-muted-foreground mt-3" data-testid="rating-component-weight-totals">
            Active weight totals: {[...totals.entries()].map(([k, v]) => `${k === ALL ? 'All sectors' : sectorName(k)} ${v}`).join(' · ')}
          </p>
        )}
      </CardContent>

      <Dialog open={open} onOpenChange={(v) => { setOpen(v); if (!v) setForm(empty); }}>
        <DialogContent>
          <DialogHeader><DialogTitle>{form.id ? 'Edit rating component' : 'New rating component'}</DialogTitle></DialogHeader>
          <div className="space-y-3">
            <div className="grid grid-cols-2 gap-3">
              <div><Label htmlFor="rc-code">Code *</Label><Input id="rc-code" value={form.code} disabled={!!form.id} onChange={(e) => setForm({ ...form, code: e.target.value })} placeholder="capital_adequacy" /></div>
              <div><Label htmlFor="rc-label">Label *</Label><Input id="rc-label" value={form.label} onChange={(e) => setForm({ ...form, label: e.target.value })} /></div>
            </div>
            <div><Label htmlFor="rc-desc">Description</Label><Input id="rc-desc" value={form.description} onChange={(e) => setForm({ ...form, description: e.target.value })} /></div>
            <div>
              <Label>Applies to sector</Label>
              <Select value={form.sector_id} disabled={!!form.id} onValueChange={(v) => setForm({ ...form, sector_id: v })}>
                <SelectTrigger aria-label="Applies to sector"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={ALL}>All sectors</SelectItem>
                  {sectors.map((s) => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div><Label htmlFor="rc-weight">Weight *</Label><Input id="rc-weight" type="number" value={form.weight} onChange={(e) => setForm({ ...form, weight: e.target.value })} /></div>
              <div><Label htmlFor="rc-order">Order</Label><Input id="rc-order" type="number" value={form.sort_order} onChange={(e) => setForm({ ...form, sort_order: e.target.value })} /></div>
            </div>
            <div className="flex items-center justify-between">
              <Label htmlFor="rc-active">Active</Label>
              <Switch id="rc-active" checked={form.is_active} onCheckedChange={(v) => setForm({ ...form, is_active: v })} />
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" disabled={save.isPending} onClick={() => setOpen(false)}>Cancel</Button>
            <Button data-rbac="prudential_supervision.manage_config" disabled={save.isPending} onClick={submit}>
              {save.isPending ? (<><Loader2 className="h-4 w-4 mr-2 animate-spin" />Saving…</>) : 'Save'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </Card>
  );
}
