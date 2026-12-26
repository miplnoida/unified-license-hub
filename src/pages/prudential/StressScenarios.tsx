/**
 * Stress scenarios: define shocks to reported amounts, have another officer approve them,
 * run an approved scenario on an institution's latest accepted return and compare the
 * capital and liquidity position before and after. Every step calls the governed server
 * routines (`prudential_stress_scenario_*`); this screen only collects and shows values.
 */
import { useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { usePrudentialEntities } from '@/hooks/usePrudentialSupervision';
import { Loader2, Plus, Trash2 } from 'lucide-react';

const sb = supabase as any;
const NONE = 'none';
type Shock = { metric_code: string; shock_type: 'percent' | 'absolute'; shock_value: string };
const emptyForm = { id: null as string | null, name: '', description: '', regulator_id: '', sector_id: NONE, shocks: [] as Shock[] };

const STATUS_LABEL: Record<string, string> = {
  draft: 'Draft', pending_approval: 'Pending approval', approved: 'Approved', returned: 'Returned', retired: 'Retired',
};
const plain = (e: any) => String(e?.message || 'The request could not be completed').replace(/^[A-Z_]+:\s*/, '').replace(/^./, (c) => c.toUpperCase());
const num = (v: any) => (v == null || v === '' ? '—' : Number(v).toLocaleString(undefined, { maximumFractionDigits: 4 }));
const shockText = (s: any) => `${s.metric_name ?? s.metric_code} ${Number(s.shock_value) >= 0 ? '+' : ''}${num(s.shock_value)}${s.shock_type === 'percent' ? '%' : ''}`;
const outcomeBadge = (o?: string | null) =>
  o === 'breach' ? <Badge variant="destructive">Breach</Badge> : o === 'warn' ? <Badge variant="secondary">Warning</Badge> : o ? <Badge variant="outline">Within limit</Badge> : <span className="text-muted-foreground">No threshold</span>;

async function call(fn: string, args: Record<string, unknown>) {
  const { data, error } = await sb.rpc(fn, args);
  if (error) throw error;
  return data;
}

export default function StressScenarios() {
  const qc = useQueryClient();
  const [params, setParams] = useSearchParams();
  const entityId = params.get('entity') || '';
  const scenarioId = params.get('scenario') || '';
  const runId = params.get('run') || '';
  const setParam = (patch: Record<string, string>) => setParams((prev) => {
    const p = new URLSearchParams(prev);
    Object.entries(patch).forEach(([k, v]) => (v ? p.set(k, v) : p.delete(k)));
    return p;
  }, { replace: true });

  const [form, setForm] = useState(emptyForm);
  const [open, setOpen] = useState(false);
  const [reasonFor, setReasonFor] = useState<null | { id: string; kind: 'return' | 'retire'; name: string }>(null);
  const [reason, setReason] = useState('');
  const [returnDef, setReturnDef] = useState('');
  const [verify, setVerify] = useState<Record<string, any>>({});

  const scenarios = useQuery({ queryKey: ['stress_scenarios'], queryFn: () => call('prudential_stress_scenarios_list', { _regulator_id: null }) as Promise<any[]> });
  const metrics = useQuery({ queryKey: ['stress_shockable_metrics'], enabled: open, queryFn: () => call('prudential_stress_shockable_metrics', {}) as Promise<any[]> });
  const regulators = useQuery({
    queryKey: ['stress_regulators'], enabled: open,
    queryFn: async () => { const { data, error } = await sb.from('regulators').select('id,name').order('name'); if (error) throw error; return (data ?? []) as any[]; },
  });
  const sectors = useQuery({
    queryKey: ['stress_sectors'], enabled: open,
    queryFn: async () => { const { data, error } = await sb.from('sectors').select('id,name').order('name'); if (error) throw error; return (data ?? []) as any[]; },
  });
  const { data: entities = [] } = usePrudentialEntities();
  const forEntity = useQuery({ queryKey: ['stress_scenarios_for_entity', entityId], enabled: !!entityId, queryFn: () => call('prudential_stress_scenarios_for_entity', { _entity_id: entityId }) as Promise<any[]> });
  const returnOptions = useQuery({
    queryKey: ['stress_return_options', entityId, scenarioId], enabled: !!entityId && !!scenarioId,
    queryFn: () => call('prudential_stress_run_return_options', { _entity_id: entityId, _scenario_id: scenarioId }) as Promise<any[]>,
  });
  const runs = useQuery({ queryKey: ['stress_runs', entityId], enabled: !!entityId, queryFn: () => call('prudential_stress_scenario_runs_list', { _entity_id: entityId }) as Promise<any[]> });
  const run = useQuery({ queryKey: ['stress_run', runId], enabled: !!runId, queryFn: () => call('prudential_stress_run_get', { _run_id: runId }) as Promise<any> });

  const refresh = () => { qc.invalidateQueries({ queryKey: ['stress_scenarios'] }); qc.invalidateQueries({ queryKey: ['stress_scenarios_for_entity'] }); };
  const onError = (e: any) => toast.error(plain(e));

  const save = useMutation({
    mutationFn: () => call('prudential_stress_scenario_save', {
      _payload: {
        name: form.name, description: form.description,
        ...(form.id ? {} : { regulator_id: form.regulator_id }),
        sector_id: form.sector_id === NONE ? '' : form.sector_id,
        shocks: form.shocks.map((s) => ({ metric_code: s.metric_code, shock_type: s.shock_type, shock_value: s.shock_value === '' ? null : Number(s.shock_value) })),
      },
      _scenario_id: form.id,
    }),
    onSuccess: () => { toast.success('Scenario saved as a draft'); setOpen(false); setForm(emptyForm); refresh(); },
    onError,
  });
  const act = useMutation({
    mutationFn: (a: { fn: string; args: Record<string, unknown>; done: string }) => call(a.fn, a.args).then(() => a.done),
    onSuccess: (done) => { toast.success(done); setReasonFor(null); setReason(''); refresh(); },
    onError,
  });
  const runScenario = useMutation({
    mutationFn: () => call('prudential_stress_scenario_run', { _entity_id: entityId, _scenario_id: scenarioId, _return_definition_id: returnDef || null }) as Promise<any>,
    onSuccess: (r) => { toast.success(`Scenario run ${r?.run_number ?? ''} recorded`); qc.invalidateQueries({ queryKey: ['stress_runs'] }); if (r?.id) setParam({ run: r.id }); },
    onError,
  });
  const verifyRun = useMutation({
    mutationFn: (id: string) => call('prudential_stress_run_verify', { _run_id: id }) as Promise<any>,
    onSuccess: (r) => { setVerify((v) => ({ ...v, [r.run_id]: r })); toast[r.matches ? 'success' : 'error'](r.matches ? 'Recalculated from the saved assumptions: same result' : 'Recalculated result differs from the saved result'); },
    onError,
  });

  const list = scenarios.data ?? [];
  const options = returnOptions.data ?? [];
  const results = run.data?.results;

  return (
    <DashboardLayout>
      <div className="space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h1 className="text-2xl font-semibold">Stress scenarios</h1>
            <p className="text-sm text-muted-foreground">Shocks to reported amounts, approved by a second officer, then applied to an institution's latest accepted return.</p>
          </div>
          <div className="flex gap-2">
            <Button variant="outline" asChild><Link to="/prudential/stress-indicators">Stress indicators</Link></Button>
            <PermissionGate module="prudential_supervision" action="manage_config">
              <Button data-rbac="prudential_supervision.manage_config" onClick={() => { setForm(emptyForm); setOpen(true); }}><Plus className="mr-2 h-4 w-4" />New scenario</Button>
            </PermissionGate>
          </div>
        </div>

        <Card>
          <CardHeader><CardTitle className="text-base">Scenarios ({list.length})</CardTitle>
            <CardDescription>Only an approved scenario can be run. The person who created, changed or submitted a scenario cannot approve it.</CardDescription></CardHeader>
          <CardContent>
            <Table>
              <TableHeader><TableRow>
                <TableHead>Scenario</TableHead><TableHead>Applies to</TableHead><TableHead>Shocks</TableHead><TableHead>Status</TableHead><TableHead>People</TableHead><TableHead />
              </TableRow></TableHeader>
              <TableBody>
                {scenarios.isLoading && <TableRow><TableCell colSpan={6} className="py-6 text-center text-muted-foreground"><Loader2 className="mr-2 inline h-4 w-4 animate-spin" />Loading scenarios…</TableCell></TableRow>}
                {scenarios.isError && <TableRow><TableCell colSpan={6} className="py-6 text-center text-destructive">Scenarios could not be loaded.</TableCell></TableRow>}
                {!scenarios.isLoading && !scenarios.isError && !list.length && <TableRow><TableCell colSpan={6} className="py-6 text-center text-muted-foreground">No stress scenarios yet.</TableCell></TableRow>}
                {list.map((s) => (
                  <TableRow key={s.id} data-testid={`scenario-${s.name}-v${s.version}`}>
                    <TableCell><div className="font-medium">{s.name} <span className="text-xs text-muted-foreground">v{s.version}</span></div>
                      {s.description && <div className="text-xs text-muted-foreground">{s.description}</div>}
                      {s.status === 'returned' && s.return_reason && <div className="text-xs text-amber-700">Returned: {s.return_reason}</div>}</TableCell>
                    <TableCell className="text-sm">{s.regulator_name ?? '—'}<div className="text-xs text-muted-foreground">{s.sector_name ?? 'All sectors'}</div></TableCell>
                    <TableCell className="text-xs">{(s.shocks ?? []).map((k: any) => <div key={k.metric_code}>{shockText(k)}</div>)}{!(s.shocks ?? []).length && '—'}</TableCell>
                    <TableCell><Badge variant={s.status === 'approved' ? 'default' : 'outline'}>{STATUS_LABEL[s.status] ?? s.status}</Badge></TableCell>
                    <TableCell className="text-xs text-muted-foreground">
                      <div>Created: {s.created_by_name ?? '—'}</div>
                      {s.submitted_by_name && <div>Submitted: {s.submitted_by_name}</div>}
                      {s.approved_by_name && <div>Approved: {s.approved_by_name}</div>}
                    </TableCell>
                    <TableCell className="text-right">
                      <PermissionGate module="prudential_supervision" action="manage_config">
                        <div className="flex flex-wrap justify-end gap-1">
                          {(['draft', 'returned', 'approved'].includes(s.status)) && !(s.status === 'approved' && s.has_open_version) && (
                            <Button size="sm" variant="ghost" onClick={() => {
                              setForm({ id: s.id, name: s.name, description: s.description ?? '', regulator_id: s.regulator_id, sector_id: s.sector_id ?? NONE,
                                shocks: (s.shocks ?? []).map((k: any) => ({ metric_code: k.metric_code, shock_type: k.shock_type, shock_value: String(k.shock_value) })) });
                              setOpen(true);
                            }}>{s.status === 'approved' ? 'New version' : 'Edit'}</Button>
                          )}
                          {['draft', 'returned'].includes(s.status) && (
                            <Button size="sm" variant="outline" disabled={act.isPending}
                              onClick={() => act.mutate({ fn: 'prudential_stress_scenario_submit', args: { _scenario_id: s.id }, done: 'Submitted for approval' })}>Submit for approval</Button>
                          )}
                          {s.status === 'pending_approval' && (s.caller_involved
                            ? <span className="text-xs text-muted-foreground">Another officer must decide</span>
                            : <>
                              <Button data-rbac="prudential_supervision.manage_config" size="sm" disabled={act.isPending}
                                onClick={() => act.mutate({ fn: 'prudential_stress_scenario_decide', args: { _scenario_id: s.id, _decision: 'approve', _reason: null }, done: 'Scenario approved' })}>Approve</Button>
                              <Button data-rbac="prudential_supervision.manage_config" size="sm" variant="outline" onClick={() => { setReason(''); setReasonFor({ id: s.id, kind: 'return', name: s.name }); }}>Return</Button>
                            </>)}
                          {s.status === 'approved' && <Button data-rbac="prudential_supervision.manage_config" size="sm" variant="ghost" onClick={() => { setReason(''); setReasonFor({ id: s.id, kind: 'retire', name: s.name }); }}>Retire</Button>}
                        </div>
                      </PermissionGate>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </CardContent>
        </Card>

        <Card>
          <CardHeader><CardTitle className="text-base">Run a scenario on an institution</CardTitle>
            <CardDescription>Uses the latest accepted return. The assumptions and result of every run are saved and cannot be changed.</CardDescription></CardHeader>
          <CardContent className="space-y-4">
            <div className="grid gap-3 md:grid-cols-4">
              <div><Label>Institution</Label>
                <Select value={entityId || NONE} onValueChange={(v) => { setReturnDef(''); setParam({ entity: v === NONE ? '' : v, scenario: '', run: '' }); }}>
                  <SelectTrigger aria-label="Institution"><SelectValue /></SelectTrigger>
                  <SelectContent><SelectItem value={NONE}>Choose institution</SelectItem>{entities.map((e: any) => <SelectItem key={e.id} value={e.id}>{e.name}</SelectItem>)}</SelectContent>
                </Select></div>
              <div><Label>Approved scenario</Label>
                <Select value={scenarioId || NONE} disabled={!entityId} onValueChange={(v) => { setReturnDef(''); setParam({ scenario: v === NONE ? '' : v }); }}>
                  <SelectTrigger aria-label="Approved scenario"><SelectValue /></SelectTrigger>
                  <SelectContent><SelectItem value={NONE}>Choose scenario</SelectItem>{(forEntity.data ?? []).map((s) => <SelectItem key={s.id} value={s.id}>{s.name} v{s.version}</SelectItem>)}</SelectContent>
                </Select>
                {entityId && forEntity.isSuccess && !(forEntity.data ?? []).length && <p className="mt-1 text-xs text-muted-foreground">No approved scenario applies to this institution.</p>}</div>
              <div><Label>Return</Label>
                <Select value={returnDef || NONE} disabled={!scenarioId || options.length <= 1} onValueChange={(v) => setReturnDef(v === NONE ? '' : v)}>
                  <SelectTrigger aria-label="Return"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value={NONE}>{options.length === 1 ? `${options[0].name} · ${options[0].period_label ?? options[0].period_end}` : 'Choose return'}</SelectItem>
                    {options.length > 1 && options.map((o) => <SelectItem key={o.return_definition_id} value={o.return_definition_id}>{o.name} · {o.period_label ?? o.period_end}</SelectItem>)}
                  </SelectContent>
                </Select>
                {scenarioId && returnOptions.isSuccess && !options.length && <p className="mt-1 text-xs text-muted-foreground">No accepted return reports the amounts this scenario shocks.</p>}</div>
              <div className="flex items-end">
                <PermissionGate module="prudential_supervision" action="edit">
                  <Button data-rbac="prudential_supervision.edit" disabled={!entityId || !scenarioId || runScenario.isPending || (options.length > 1 && !returnDef)} onClick={() => runScenario.mutate()}>
                    {runScenario.isPending ? <><Loader2 className="mr-2 h-4 w-4 animate-spin" />Running…</> : 'Run scenario'}
                  </Button>
                </PermissionGate>
              </div>
            </div>

            {entityId && (
              <div>
                <h3 className="mb-2 text-sm font-medium">Saved runs for this institution ({(runs.data ?? []).length})</h3>
                <Table>
                  <TableHeader><TableRow><TableHead>Run</TableHead><TableHead>Scenario</TableHead><TableHead>Return</TableHead><TableHead>Run by</TableHead><TableHead>Breaches before → after</TableHead><TableHead>Check</TableHead><TableHead /></TableRow></TableHeader>
                  <TableBody>
                    {runs.isError && <TableRow><TableCell colSpan={7} className="py-4 text-center text-destructive">Runs could not be loaded.</TableCell></TableRow>}
                    {runs.isSuccess && !(runs.data ?? []).length && <TableRow><TableCell colSpan={7} className="py-4 text-center text-muted-foreground">No scenario has been run for this institution.</TableCell></TableRow>}
                    {(runs.data ?? []).map((r) => (
                      <TableRow key={r.id} data-testid={`stress-run-${r.run_number}`} className={r.id === runId ? 'bg-muted/50' : undefined}>
                        <TableCell className="font-mono text-xs">#{r.run_number}<div className="text-muted-foreground">{String(r.run_at).slice(0, 16).replace('T', ' ')}</div></TableCell>
                        <TableCell className="text-sm">{r.scenario_name} v{r.scenario_version}</TableCell>
                        <TableCell className="text-sm">{r.filing_reference ?? r.return_name}<div className="text-xs text-muted-foreground">period end {r.period_end}</div></TableCell>
                        <TableCell className="text-sm">{r.run_by_name ?? '—'}</TableCell>
                        <TableCell className="text-sm">{r.summary?.baseline_breaches ?? 0} → {r.summary?.shocked_breaches ?? 0}<div className="text-xs text-muted-foreground">warnings {r.summary?.baseline_warnings ?? 0} → {r.summary?.shocked_warnings ?? 0}</div></TableCell>
                        <TableCell className="text-xs">{verify[r.id] ? (verify[r.id].matches ? <Badge variant="outline">Same result on re-run</Badge> : <Badge variant="destructive">Differs</Badge>) : '—'}</TableCell>
                        <TableCell className="text-right">
                          <Button size="sm" variant="ghost" onClick={() => setParam({ run: r.id })}>View</Button>
                          <Button size="sm" variant="ghost" disabled={verifyRun.isPending} onClick={() => verifyRun.mutate(r.id)}>Recalculate and compare</Button>
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </div>
            )}

            {runId && run.isError && <p className="text-sm text-destructive">This run is not available to you.</p>}
            {runId && results && (
              <div className="space-y-3" data-testid="stress-run-result">
                <div className="rounded-md border bg-muted/40 p-3 text-sm">
                  <div className="font-medium">Run #{run.data.run_number} · {run.data.inputs?.scenario?.name} v{run.data.scenario_version} · {run.data.inputs?.return?.filing_reference ?? run.data.return_name}</div>
                  <div className="text-muted-foreground">
                    Breaches {results.summary?.baseline_breaches ?? 0} → {results.summary?.shocked_breaches ?? 0} · warnings {results.summary?.baseline_warnings ?? 0} → {results.summary?.shocked_warnings ?? 0}
                    {(results.summary?.worsened ?? []).length ? ` · worsened: ${(results.summary.worsened as string[]).join(', ')}` : ' · no measure worsened'}
                    {run.data.thresholds_changed ? ' · thresholds have changed since the return period' : ''}
                  </div>
                </div>
                <Table>
                  <TableHeader><TableRow><TableHead>Ratio</TableHead><TableHead className="text-right">Before</TableHead><TableHead className="text-right">After shock</TableHead><TableHead className="text-right">Change</TableHead><TableHead>Before</TableHead><TableHead>After</TableHead></TableRow></TableHeader>
                  <TableBody>
                    {(results.ratios ?? []).map((r: any) => {
                      const b = r.baseline?.value, s = r.shocked?.value;
                      return (
                        <TableRow key={r.code}>
                          <TableCell className="text-sm">{r.name}<div className="font-mono text-xs text-muted-foreground">{r.expression}</div></TableCell>
                          <TableCell className="text-right font-mono text-sm">{num(b)}</TableCell>
                          <TableCell className="text-right font-mono text-sm">{num(s)}</TableCell>
                          <TableCell className="text-right font-mono text-sm">{b != null && s != null ? num(Number(s) - Number(b)) : '—'}</TableCell>
                          <TableCell>{outcomeBadge(r.baseline_outcome)}</TableCell>
                          <TableCell>{outcomeBadge(r.shocked_outcome)}</TableCell>
                        </TableRow>
                      );
                    })}
                  </TableBody>
                </Table>
                <Table>
                  <TableHeader><TableRow><TableHead>Reported amount</TableHead><TableHead className="text-right">Reported</TableHead><TableHead>Shock</TableHead><TableHead className="text-right">After shock</TableHead></TableRow></TableHeader>
                  <TableBody>
                    {(results.amounts ?? []).filter((a: any) => a.shock_type).map((a: any) => (
                      <TableRow key={a.code}>
                        <TableCell className="text-sm">{a.name} <span className="font-mono text-xs text-muted-foreground">{a.code}</span></TableCell>
                        <TableCell className="text-right font-mono text-sm">{num(a.reported)}</TableCell>
                        <TableCell className="text-sm">{Number(a.shock_value) >= 0 ? '+' : ''}{num(a.shock_value)}{a.shock_type === 'percent' ? '%' : ''}</TableCell>
                        <TableCell className="text-right font-mono text-sm">{num(a.shocked)}</TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
                {(results.shocks_not_applied ?? []).length > 0 && (
                  <p className="text-xs text-amber-700">Not applied (amount not reported on this return): {(results.shocks_not_applied as any[]).map((k) => k.code).join(', ')}</p>
                )}
              </div>
            )}
          </CardContent>
        </Card>
      </div>

      <Dialog open={open} onOpenChange={(v) => { setOpen(v); if (!v) setForm(emptyForm); }}>
        <DialogContent className="max-h-[90vh] max-w-2xl overflow-y-auto">
          <DialogHeader><DialogTitle>{form.id ? 'Change scenario' : 'New stress scenario'}</DialogTitle></DialogHeader>
          <div className="space-y-3">
            <div><Label htmlFor="sc-name">Name <span className="text-destructive">*</span></Label><Input id="sc-name" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} /></div>
            <div><Label htmlFor="sc-desc">Description</Label><Input id="sc-desc" value={form.description} onChange={(e) => setForm({ ...form, description: e.target.value })} /></div>
            <div className="grid grid-cols-2 gap-3">
              <div><Label>Regulator <span className="text-destructive">*</span></Label>
                <Select value={form.regulator_id || NONE} disabled={!!form.id} onValueChange={(v) => setForm({ ...form, regulator_id: v === NONE ? '' : v })}>
                  <SelectTrigger aria-label="Regulator"><SelectValue /></SelectTrigger>
                  <SelectContent><SelectItem value={NONE}>Choose regulator</SelectItem>{(regulators.data ?? []).map((r) => <SelectItem key={r.id} value={r.id}>{r.name}</SelectItem>)}</SelectContent>
                </Select></div>
              <div><Label>Sector</Label>
                <Select value={form.sector_id} onValueChange={(v) => setForm({ ...form, sector_id: v })}>
                  <SelectTrigger aria-label="Sector"><SelectValue /></SelectTrigger>
                  <SelectContent><SelectItem value={NONE}>All sectors</SelectItem>{(sectors.data ?? []).map((s) => <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>)}</SelectContent>
                </Select></div>
            </div>
            <div className="space-y-2">
              <Label>Shocks to reported amounts</Label>
              {form.shocks.map((s, i) => {
                const set = (patch: Partial<Shock>) => setForm({ ...form, shocks: form.shocks.map((x, idx) => (idx === i ? { ...x, ...patch } : x)) });
                return (
                  <div key={i} className="flex flex-wrap items-end gap-2 rounded-md border p-2">
                    <div className="min-w-[12rem] flex-1"><Label className="text-xs">Amount</Label>
                      <Select value={s.metric_code || NONE} onValueChange={(v) => set({ metric_code: v === NONE ? '' : v })}>
                        <SelectTrigger aria-label={`Shock ${i + 1} amount`}><SelectValue /></SelectTrigger>
                        <SelectContent><SelectItem value={NONE}>Choose amount</SelectItem>{(metrics.data ?? []).map((m) => <SelectItem key={m.code} value={m.code}>{m.name}</SelectItem>)}</SelectContent>
                      </Select></div>
                    <div className="w-36"><Label className="text-xs">Change type</Label>
                      <Select value={s.shock_type} onValueChange={(v) => set({ shock_type: v as Shock['shock_type'] })}>
                        <SelectTrigger aria-label={`Shock ${i + 1} change type`}><SelectValue /></SelectTrigger>
                        <SelectContent><SelectItem value="percent">Percent</SelectItem><SelectItem value="absolute">Absolute amount</SelectItem></SelectContent>
                      </Select></div>
                    <div className="w-32"><Label className="text-xs" htmlFor={`sc-shock-${i}`}>Change</Label>
                      <Input id={`sc-shock-${i}`} type="number" value={s.shock_value} onChange={(e) => set({ shock_value: e.target.value })} placeholder="-20" /></div>
                    <Button size="sm" variant="ghost" aria-label={`Remove shock ${i + 1}`} onClick={() => setForm({ ...form, shocks: form.shocks.filter((_, idx) => idx !== i) })}><Trash2 className="h-4 w-4 text-destructive" /></Button>
                  </div>
                );
              })}
              <Button size="sm" variant="outline" onClick={() => setForm({ ...form, shocks: [...form.shocks, { metric_code: '', shock_type: 'percent', shock_value: '' }] })}><Plus className="mr-2 h-4 w-4" />Add shock</Button>
              <p className="text-xs text-muted-foreground">A negative percent reduces the amount. Ratios are recalculated from the shocked amounts; a ratio itself cannot be shocked.</p>
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" disabled={save.isPending} onClick={() => setOpen(false)}>Cancel</Button>
            <Button data-rbac="prudential_supervision.manage_config" disabled={save.isPending} onClick={() => save.mutate()}>
              {save.isPending ? <><Loader2 className="mr-2 h-4 w-4 animate-spin" />Saving…</> : 'Save draft'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={!!reasonFor} onOpenChange={(v) => { if (!v) setReasonFor(null); }}>
        <DialogContent>
          <DialogHeader><DialogTitle>{reasonFor?.kind === 'return' ? 'Return scenario' : 'Retire scenario'}: {reasonFor?.name}</DialogTitle></DialogHeader>
          <div><Label htmlFor="sc-reason">Reason <span className="text-destructive">*</span></Label>
            <Textarea id="sc-reason" rows={3} value={reason} onChange={(e) => setReason(e.target.value)} placeholder="At least 10 characters" /></div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setReasonFor(null)}>Cancel</Button>
            <Button disabled={act.isPending} onClick={() => reasonFor && act.mutate(reasonFor.kind === 'return'
              ? { fn: 'prudential_stress_scenario_decide', args: { _scenario_id: reasonFor.id, _decision: 'return', _reason: reason }, done: 'Scenario returned' }
              : { fn: 'prudential_stress_scenario_retire', args: { _scenario_id: reasonFor.id, _reason: reason }, done: 'Scenario retired' })}>Confirm</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </DashboardLayout>
  );
}
