// Stress scenarios (PRU-22): approved "what if" shocks run against an institution's latest accepted return.
// Scenarios are drafted and approved by different people; runs are stored server-side and never change the return.
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { GuardedButton } from '@/components/auth/GuardedButton';
import { formatDateTime } from '@/lib/datetime';

// eslint-disable-next-line @typescript-eslint/no-explicit-any -- these tables/RPCs are newer than the generated types
const sb = supabase as any;

type Shock = { metric_code: string; type: 'pct' | 'abs'; value: number };
type Scenario = { id: string; name: string; description: string | null; shocks: Shock[]; status: string };
type Run = {
  id: string; scenario_snapshot: { name: string }; period_label: string | null; breaches: number; warnings: number;
  run_at: string; results: Array<{ metric_code: string; label: string; source: string; base_value: number | null;
    stressed_value: number | null; base_level: string | null; stressed_level: string | null }>;
};

const fmt = (v: number | null) => (v == null ? '—' : Number(v).toLocaleString(undefined, { maximumFractionDigits: 2 }));
const levelTone = (l: string | null) =>
  l === 'breach' ? 'bg-red-100 text-red-800' : l === 'warn' ? 'bg-amber-100 text-amber-800' : l === 'ok' ? 'bg-emerald-100 text-emerald-800' : '';
const errText = (e: unknown) => (e instanceof Error ? e.message : (e as { message?: string })?.message) ?? 'The request failed';

export function StressScenarioPanel({ entityId }: { entityId: string }) {
  const qc = useQueryClient();
  const [scenarioId, setScenarioId] = useState('');
  const [selectedRun, setSelectedRun] = useState<string | null>(null);
  const [draft, setDraft] = useState({ name: '', metric_code: '', type: 'pct' as 'pct' | 'abs', value: '' });

  const scenarios = useQuery({
    queryKey: ['stress-scenarios'],
    queryFn: async () => {
      const { data, error } = await sb.from('prudential_stress_scenarios').select('*').neq('status', 'retired').order('name');
      if (error) throw error;
      return (data ?? []) as Scenario[];
    },
  });
  const runs = useQuery({
    queryKey: ['stress-runs', entityId],
    queryFn: async () => {
      const { data, error } = await sb.from('prudential_stress_runs').select('*').eq('entity_id', entityId)
        .order('run_at', { ascending: false }).limit(20);
      if (error) throw error;
      return (data ?? []) as Run[];
    },
  });

  const run = useMutation({
    mutationFn: async () => {
      const { data, error } = await sb.rpc('prudential_stress_run', { _scenario_id: scenarioId, _entity_id: entityId });
      if (error) throw error;
      return data as Run;
    },
    onSuccess: (r) => {
      qc.invalidateQueries({ queryKey: ['stress-runs', entityId] });
      setSelectedRun(r.id);
      toast.success(`Scenario run — ${r.breaches} breach(es), ${r.warnings} warning(s) under stress`);
    },
    onError: (e) => toast.error(errText(e)),
  });
  const save = useMutation({
    mutationFn: async () => {
      const shocks: Shock[] = [{ metric_code: draft.metric_code.trim(), type: draft.type, value: Number(draft.value) }];
      const { error } = await sb.rpc('prudential_stress_scenario_save', {
        _id: null, _name: draft.name, _description: null, _shocks: shocks,
      });
      if (error) throw error;
    },
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['stress-scenarios'] });
      setDraft({ name: '', metric_code: '', type: 'pct', value: '' });
      toast.success('Scenario saved as draft — a different officer must approve it');
    },
    onError: (e) => toast.error(errText(e)),
  });
  const approve = useMutation({
    mutationFn: async (id: string) => {
      const { error } = await sb.rpc('prudential_stress_scenario_set_status', { _id: id, _status: 'approved' });
      if (error) throw error;
    },
    onSuccess: () => { qc.invalidateQueries({ queryKey: ['stress-scenarios'] }); toast.success('Scenario approved'); },
    onError: (e) => toast.error(errText(e)),
  });

  const approved = (scenarios.data ?? []).filter((s) => s.status === 'approved');
  const drafts = (scenarios.data ?? []).filter((s) => s.status === 'draft');
  const shown = (runs.data ?? []).find((r) => r.id === selectedRun) ?? runs.data?.[0];

  return (
    <Card className="mt-4">
      <CardHeader className="pb-2"><CardTitle className="text-base">Stress scenarios</CardTitle></CardHeader>
      <CardContent className="space-y-4">
        <p className="text-xs text-muted-foreground">
          Runs an approved scenario against the institution's latest accepted return. The return itself is not changed.
        </p>
        {scenarios.error && <p className="text-sm text-destructive">Scenarios could not be loaded: {errText(scenarios.error)}</p>}
        <div className="flex flex-wrap items-end gap-2">
          <div className="min-w-[240px]">
            <Label>Approved scenario</Label>
            <Select value={scenarioId} onValueChange={setScenarioId}>
              <SelectTrigger><SelectValue placeholder={approved.length ? 'Choose a scenario' : 'No approved scenarios'} /></SelectTrigger>
              <SelectContent>{approved.map((s) => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}</SelectContent>
            </Select>
          </div>
          <PermissionGate module="prudential_supervision" action="edit">
            <Button size="sm" disabled={!scenarioId || run.isPending} onClick={() => run.mutate()}>Run scenario</Button>
          </PermissionGate>
        </div>

        {runs.error && <p className="text-sm text-destructive">Runs could not be loaded: {errText(runs.error)}</p>}
        {!!runs.data?.length && (
          <div className="space-y-2">
            <Select value={shown?.id ?? ''} onValueChange={setSelectedRun}>
              <SelectTrigger className="max-w-md"><SelectValue /></SelectTrigger>
              <SelectContent>
                {runs.data.map((r) => (
                  <SelectItem key={r.id} value={r.id}>
                    {r.scenario_snapshot?.name} · {r.period_label ?? '—'} · {formatDateTime(r.run_at)}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
            {shown && (
              <Table>
                <TableHeader><TableRow>
                  <TableHead>Measure</TableHead><TableHead>Basis</TableHead><TableHead>Reported / calculated</TableHead>
                  <TableHead>Under stress</TableHead><TableHead>Threshold result</TableHead>
                </TableRow></TableHeader>
                <TableBody>
                  {shown.results.map((x) => (
                    <TableRow key={x.metric_code}>
                      <TableCell>{x.label ?? x.metric_code}</TableCell>
                      <TableCell className="text-xs text-muted-foreground">{x.source}</TableCell>
                      <TableCell className="tabular-nums">{fmt(x.base_value)}</TableCell>
                      <TableCell className="tabular-nums">{fmt(x.stressed_value)}</TableCell>
                      <TableCell>
                        {x.stressed_level
                          ? <Badge variant="outline" className={levelTone(x.stressed_level)}>{x.base_level} → {x.stressed_level}</Badge>
                          : <span className="text-xs text-muted-foreground">No threshold</span>}
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}
          </div>
        )}

        <PermissionGate module="prudential_supervision" action="manage_config">
          <div className="border-t pt-3 space-y-2">
            <p className="text-sm font-medium">Draft a scenario (one shock)</p>
            <div className="flex flex-wrap items-end gap-2">
              <div><Label>Name</Label><Input value={draft.name} onChange={(e) => setDraft({ ...draft, name: e.target.value })} /></div>
              <div><Label>Metric code</Label><Input value={draft.metric_code} onChange={(e) => setDraft({ ...draft, metric_code: e.target.value })} /></div>
              <div className="w-36"><Label>Change</Label>
                <Select value={draft.type} onValueChange={(v) => setDraft({ ...draft, type: v as 'pct' | 'abs' })}>
                  <SelectTrigger><SelectValue /></SelectTrigger>
                  <SelectContent><SelectItem value="pct">Percent</SelectItem><SelectItem value="abs">Amount</SelectItem></SelectContent>
                </Select>
              </div>
              <div className="w-28"><Label>Value</Label><Input type="number" value={draft.value} onChange={(e) => setDraft({ ...draft, value: e.target.value })} /></div>
              <Button size="sm" variant="outline" disabled={save.isPending || !draft.name || !draft.metric_code || draft.value === ''}
                onClick={() => save.mutate()}>Save draft</Button>
            </div>
            {drafts.map((s) => (
              <div key={s.id} className="flex items-center gap-2 text-sm">
                <Badge variant="outline">draft</Badge>
                <span>{s.name}</span>
                <span className="text-xs text-muted-foreground">
                  {s.shocks.map((k) => `${k.metric_code} ${k.value > 0 ? '+' : ''}${k.value}${k.type === 'pct' ? '%' : ''}`).join(', ')}
                </span>
                <GuardedButton module="prudential_supervision" action="manage_config" size="sm" variant="ghost"
                  disabled={approve.isPending} onClick={() => approve.mutate(s.id)}>Approve</GuardedButton>
              </div>
            ))}
          </div>
        </PermissionGate>
      </CardContent>
    </Card>
  );
}
