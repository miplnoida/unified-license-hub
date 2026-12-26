import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { useAssessments, useUpsertAssessment, usePrudentialEntities } from '@/hooks/usePrudentialSupervision';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle, DialogTrigger } from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Link, useSearchParams } from 'react-router-dom';
import { Plus, Loader2 } from 'lucide-react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';

export default function AssessmentsList() {
  const [params] = useSearchParams();
  const entityFilter = params.get('entity') || undefined;
  const returnParam = params.get('return') || undefined;
  const { data = [] } = useAssessments(entityFilter ? { entity_id: entityFilter } : undefined);
  const { data: entities = [] } = usePrudentialEntities();
  const upsert = useUpsertAssessment();
  const [open, setOpen] = useState(false);
  const [entityId, setEntityId] = useState(entityFilter || '');
  const [periodStart, setPeriodStart] = useState('');
  const [periodEnd, setPeriodEnd] = useState('');
  const periodInvalid = !!periodStart && !!periodEnd && periodEnd < periodStart;
  const [returnId, setReturnId] = useState(returnParam || '');
  // Accepted filings of the chosen institution; the server still decides whether the filing may be bound.
  const { data: acceptedFilings = [], isError: filingsError } = useQuery({
    queryKey: ['prudential_assessment_accepted_filings', entityId],
    enabled: !!entityId && open,
    queryFn: async () => {
      const { data, error } = await (supabase as any)
        .from('return_filings')
        .select('id, filing_reference, accepted_at, reporting_periods(period_label, period_start, period_end)')
        .eq('entity_id', entityId)
        .not('accepted_version_id', 'is', null)
        .order('accepted_at', { ascending: false })
        .order('id')
        .limit(200);
      if (error) throw error;
      return (data ?? []) as any[];
    },
  });

  return (
    <DashboardLayout>
      <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h1 className="text-2xl font-semibold">Supervisory Assessments</h1>
        <Dialog open={open} onOpenChange={setOpen}>
          <DialogTrigger asChild><Button data-rbac="prudential_supervision.create" size="sm"><Plus className="h-4 w-4 mr-2" />New assessment</Button></DialogTrigger>
          <DialogContent>
            <DialogHeader><DialogTitle>New assessment</DialogTitle></DialogHeader>
            <div className="space-y-3">
              <div><Label>Entity</Label>
                <Select value={entityId} onValueChange={(v) => { setEntityId(v); setReturnId(''); }}>
                  <SelectTrigger aria-label="Entity"><SelectValue placeholder="Choose entity" /></SelectTrigger>
                  <SelectContent>{entities.map((e: any) => <SelectItem key={e.id} value={e.id}>{e.name}</SelectItem>)}</SelectContent>
                </Select>
              </div>
              <div className="grid grid-cols-2 gap-2">
                <div><Label>Period start</Label><Input type="date" value={periodStart} onChange={(e) => setPeriodStart(e.target.value)} /></div>
                <div><Label>Period end</Label><Input type="date" value={periodEnd} aria-invalid={periodInvalid} aria-describedby={periodInvalid ? 'period-problem' : undefined} onChange={(e) => setPeriodEnd(e.target.value)} />
                  {periodInvalid && <p id="period-problem" role="alert" className="mt-1 text-xs text-destructive">The period end must be on or after the period start.</p>}</div>
              </div>
              <div><Label>Accepted return relied on (optional)</Label>
                <Select value={returnId || 'none'} disabled={!entityId} onValueChange={(v) => {
                  const next = v === 'none' ? '' : v;
                  setReturnId(next);
                  const f = acceptedFilings.find((x) => x.id === next);
                  if (f?.reporting_periods?.period_start && !periodStart) setPeriodStart(f.reporting_periods.period_start);
                  if (f?.reporting_periods?.period_end && !periodEnd) setPeriodEnd(f.reporting_periods.period_end);
                }}>
                  <SelectTrigger aria-label="Accepted return relied on"><SelectValue placeholder="No return selected" /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="none">No return selected</SelectItem>
                    {returnId && !acceptedFilings.some((f) => f.id === returnId) ? <SelectItem value={returnId}>Selected return</SelectItem> : null}
                    {acceptedFilings.map((f) => (
                      <SelectItem key={f.id} value={f.id}>
                        {f.filing_reference ?? 'Return'} · {f.reporting_periods?.period_label ?? f.reporting_periods?.period_end ?? 'period not stated'}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
                <p className="mt-1 text-xs text-muted-foreground">
                  {!entityId ? 'Choose the entity first.'
                    : filingsError ? 'Accepted returns could not be loaded.'
                    : acceptedFilings.length === 0 ? 'This institution has no accepted return you can read.'
                    : 'The figures of the accepted version become the evidence of the assessment.'}
                </p>
              </div>
            </div>
            <DialogFooter>
              <Button disabled={!entityId || periodInvalid || upsert.isPending} onClick={async () => {
                if (upsert.isPending) return;
                try {
                  const r = await upsert.mutateAsync({ entity_id: entityId, return_id: returnId || null, period_start: periodStart || null, period_end: periodEnd || null, status: 'draft' } as any);
                  setOpen(false);
                  if (r?.id) window.location.href = `/prudential/assessments/${r.id}`;
                } catch { /* toast from hook */ }
              }}>
                {upsert.isPending ? (<><Loader2 className="h-4 w-4 mr-2 animate-spin" />Creating…</>) : 'Create'}
              </Button>
            </DialogFooter>
          </DialogContent>
        </Dialog>
      </div>

      <Card><CardHeader><CardTitle>Assessments ({data.length})</CardTitle></CardHeader><CardContent>
        <Table><TableHeader><TableRow>
          <TableHead>Entity</TableHead><TableHead>Period</TableHead><TableHead>Rating</TableHead><TableHead>Status</TableHead><TableHead>Updated</TableHead><TableHead></TableHead>
        </TableRow></TableHeader>
        <TableBody>
          {data.map((a: any) => (
            <TableRow key={a.id}>
              <TableCell>{a.licensees?.name || a.entity_id.slice(0,8)}</TableCell>
              <TableCell>{a.period_start} → {a.period_end}</TableCell>
              <TableCell><Badge>{a.overall_rating || '—'}</Badge></TableCell>
              <TableCell><Badge variant="outline">{a.status}</Badge></TableCell>
              <TableCell>{new Date(a.updated_at).toLocaleDateString()}</TableCell>
              <TableCell className="text-right"><Link className="text-primary underline" to={`/prudential/assessments/${a.id}`}>Open</Link></TableCell>
            </TableRow>
          ))}
          {!data.length && <TableRow><TableCell colSpan={6} className="text-center py-6 text-muted-foreground">No assessments.</TableCell></TableRow>}
        </TableBody></Table>
      </CardContent></Card>
      </div>
    </DashboardLayout>
  );
}
