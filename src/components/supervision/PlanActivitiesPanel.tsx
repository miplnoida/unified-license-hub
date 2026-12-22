/**
 * Risk basis, planned activities, officer workload and governed changes of a
 * supervisory plan. Every write goes through a server routine that decides
 * authority, scope, separation of duties and history.
 */
import { useMemo, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Textarea } from '@/components/ui/textarea';
import { GuardedButton } from '@/components/auth/GuardedButton';
import { formatDate } from '@/lib/datetime';
import { engagementLabel } from '@/lib/supervisoryEngagement';
import { fetchProfileNames } from '@/lib/profileNames';
import { PRIORITY_LABEL, describeAnnualPlanRefusal, planWorkload, type PlanPriority } from '@/lib/annualPlan';

const sb = supabase as any;
const humanise = (s?: string | null) => (s ? s.replace(/_/g, ' ').toLowerCase().replace(/\b\w/g, (c) => c.toUpperCase()) : '—');
const EXAM_FROM_PLAN_READY = true;
const BUCKET_LABEL: Record<string, string> = { SCHEDULED: 'Scheduled', OVERDUE: 'Overdue', COMPLETED: 'Completed', CANCELLED: 'Cancelled' };

type Dialogue =
  | { kind: 'REASSIGN' | 'DEFER' | 'COMPLETE' | 'EXAM'; item: any }
  | { kind: 'SCOPE' }
  | { kind: 'DECIDE'; change: any; decision: 'approve' | 'reject' };

export function PlanActivitiesPanel({ plan }: { plan: any }) {
  const qc = useQueryClient();
  const navigate = useNavigate();
  const planId: string = plan.id;
  const [dlg, setDlg] = useState<Dialogue | null>(null);
  const [reason, setReason] = useState('');
  const [value, setValue] = useState('');
  const [exam, setExam] = useState({ lead: '', start: '', end: '', pStart: '', pEnd: '' });
  const [saving, setSaving] = useState(false);

  const items = useQuery({
    queryKey: ['plan-schedule', planId],
    queryFn: async () => {
      const { data, error } = await sb.from('supervisory_plan_schedule').select('*').eq('plan_id', planId).order('due_date').order('item_id');
      if (error) throw error;
      return (data ?? []) as any[];
    },
  });
  const changes = useQuery({
    queryKey: ['plan-changes', planId],
    queryFn: async () => {
      const { data, error } = await sb.from('supervisory_plan_change').select('*').eq('plan_id', planId).order('requested_at', { ascending: false });
      if (error) throw error;
      return (data ?? []) as any[];
    },
  });
  const personIds = useMemo(() => {
    const ids = new Set<string>();
    (items.data ?? []).forEach((i) => i.owner_id && ids.add(i.owner_id));
    (changes.data ?? []).forEach((c) => {
      [c.requested_by, c.decided_by, c.from_value?.owner_id, c.to_value?.owner_id].forEach((x) => x && ids.add(x));
    });
    return [...ids].sort();
  }, [items.data, changes.data]);
  const names = useQuery({
    queryKey: ['plan-people', personIds.join(',')],
    enabled: personIds.length > 0,
    queryFn: async () => {
      const { data } = await fetchProfileNames(personIds);
      return new Map(data.map((p) => [p.id, p.full_name || p.email || 'Officer']));
    },
  });
  const person = (id?: string | null) => (id ? names.data?.get(id) ?? 'Officer' : 'Not assigned');
  const dlgEntity = dlg && 'item' in dlg ? dlg.item.entity_id : null;
  const officers = useQuery({
    queryKey: ['plan-eligible-officers', dlgEntity, dlg?.kind === 'EXAM'],
    enabled: !!dlgEntity && (dlg?.kind === 'REASSIGN' || dlg?.kind === 'EXAM'),
    queryFn: async () => {
      const { data, error } = await sb.rpc(dlg?.kind === 'EXAM' ? 'examination_eligible_leads' : 'supervisory_plan_eligible_officers', { _entity_id: dlgEntity });
      if (error) throw error;
      return (data ?? []) as { user_id: string; full_name: string }[];
    },
  });

  const refresh = async () => {
    await Promise.all([
      qc.invalidateQueries({ queryKey: ['plan-schedule'] }),
      qc.invalidateQueries({ queryKey: ['plan-changes', planId] }),
      qc.invalidateQueries({ queryKey: ['canonical-supervisory-plan', planId] }),
    ]);
  };
  const open = (d: Dialogue) => { setReason(''); setValue(''); setExam({ lead: '', start: '', end: '', pStart: '', pEnd: '' }); setDlg(d); };

  const run = async () => {
    if (!dlg) return;
    setSaving(true);
    try {
      if (dlg.kind === 'REASSIGN' || dlg.kind === 'DEFER' || dlg.kind === 'SCOPE') {
        const { data, error } = await sb.rpc('supervisory_plan_change_request', {
          _plan_id: planId, _item_id: dlg.kind === 'SCOPE' ? null : dlg.item.item_id, _change_type: dlg.kind,
          _new_owner_id: dlg.kind === 'REASSIGN' ? value || null : null,
          _new_due_date: dlg.kind === 'DEFER' ? value || null : null,
          _new_scope: dlg.kind === 'SCOPE' ? value : null, _reason: reason,
        });
        if (error) throw error;
        toast.success(data?.status === 'PENDING' ? 'Change sent for approval' : 'Change applied');
      } else if (dlg.kind === 'DECIDE') {
        const { error } = await sb.rpc('supervisory_plan_change_decide', { _change_id: dlg.change.id, _decision: dlg.decision, _reason: reason || null });
        if (error) throw error;
        toast.success(dlg.decision === 'approve' ? 'Change approved and applied' : 'Change rejected');
      } else if (dlg.kind === 'COMPLETE') {
        const { error } = await sb.rpc('supervisory_plan_activity_set_status', { _item_id: dlg.item.item_id, _status: 'COMPLETED', _note: reason });
        if (error) throw error;
        toast.success('Activity completed');
      } else if (dlg.kind === 'EXAM') {
        const { data, error } = await sb.rpc('examination_create_from_plan', {
          _item_id: dlg.item.item_id,
          _payload: { lead_examiner_id: exam.lead || null, fieldwork_start: exam.start || null, fieldwork_end: exam.end || null,
            period_under_review_start: exam.pStart || null, period_under_review_end: exam.pEnd || null },
        });
        if (error) throw error;
        toast.success(`Examination ${data?.reference ?? ''} opened from the plan`.replace('  ', ' '));
        setDlg(null);
        await refresh();
        if (data?.id) navigate(`/supervision/examinations/${data.id}`);
        return;
      }
      setDlg(null);
      await refresh();
    } catch (e: any) {
      toast.error(describeAnnualPlanRefusal(e?.message));
    } finally {
      setSaving(false);
    }
  };

  const basis: any[] = Array.isArray(plan.risk_basis) ? plan.risk_basis : [];
  const rows = items.data ?? [];
  const workload = planWorkload(rows.map((r) => ({ owner_id: r.owner_id, owner_name: person(r.owner_id), planned_days: r.planned_days, status: r.status, bucket: r.bucket })));
  const closed = ['COMPLETED', 'CANCELLED'].includes(plan.status);
  const started = ['APPROVED', 'ACTIVE'].includes(plan.status);
  const title = !dlg ? '' : dlg.kind === 'REASSIGN' ? 'Reassign activity' : dlg.kind === 'DEFER' ? 'Defer activity' : dlg.kind === 'SCOPE' ? 'Amend plan scope'
    : dlg.kind === 'COMPLETE' ? 'Complete activity' : dlg.kind === 'EXAM' ? 'Open examination from the plan' : (dlg as any).decision === 'approve' ? 'Approve plan change' : 'Reject plan change';
  const describeChange = (c: any) => c.change_type === 'REASSIGN' ? `${person(c.from_value?.owner_id)} → ${person(c.to_value?.owner_id)}`
    : c.change_type === 'DEFER' ? `${c.from_value?.due_date ?? '—'} → ${c.to_value?.due_date ?? '—'}`
    : `${c.from_value?.scope ?? 'No scope recorded'} → ${c.to_value?.scope ?? ''}`;
  const itemTitle = (id?: string | null) => rows.find((r) => r.item_id === id)?.entity_name ?? 'Plan scope';

  if (!basis.length && !rows.length && !(changes.data ?? []).length) return null;

  return (
    <>
      {basis.length > 0 && (
        <Card className="mt-4">
          <CardHeader>
            <CardTitle className="text-base">Risk basis</CardTitle>
            <CardDescription>The published risk ratings the plan was built on, as they stood when the plan was created.</CardDescription>
          </CardHeader>
          <CardContent>
            <Table data-testid="plan-risk-basis">
              <TableHeader><TableRow><TableHead>Institution</TableHead><TableHead>Published rating</TableHead><TableHead>Rating version</TableHead><TableHead>Published</TableHead><TableHead>Priority</TableHead><TableHead /></TableRow></TableHeader>
              <TableBody>
                {basis.map((b) => (
                  <TableRow key={b.entity_id}>
                    <TableCell><Link className="text-primary hover:underline" to={`/entities/${b.entity_id}`}>{b.entity_name}</Link></TableCell>
                    <TableCell>{b.rating}</TableCell>
                    <TableCell>v{b.version_number}</TableCell>
                    <TableCell>{b.published_at ? formatDate(b.published_at) : '—'}</TableCell>
                    <TableCell><Badge variant="outline">{PRIORITY_LABEL[b.priority as PlanPriority] ?? humanise(b.priority)}</Badge></TableCell>
                    <TableCell className="text-right">{b.assessment_id ? <Link className="text-primary hover:underline text-xs" to={`/prudential/assessments/${b.assessment_id}`}>Open assessment</Link> : null}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
            <p className="mt-3 text-sm text-muted-foreground">Planned resources: <span className="font-mono">{Number(plan.resource_days ?? 0)}</span> days.</p>
          </CardContent>
        </Card>
      )}

      <Card className="mt-4">
        <CardHeader className="flex flex-row items-start justify-between gap-4">
          <div>
            <CardTitle className="text-base">Planned activities</CardTitle>
            <CardDescription>Reassigning or deferring an activity needs a reason; after submission another officer approves the change.</CardDescription>
          </div>
          {!closed && (
            <GuardedButton module="prudential_supervision" action="record_camels_assessment" size="sm" variant="outline" onClick={() => open({ kind: 'SCOPE' })}>Amend scope</GuardedButton>
          )}
        </CardHeader>
        <CardContent>
          {items.isError ? <p className="text-sm text-destructive">Planned activities could not be loaded.</p>
            : rows.length === 0 ? <p className="text-sm text-muted-foreground">No planned activities.</p> : (
              <Table data-testid="plan-activities">
                <TableHeader><TableRow>
                  <TableHead>Institution</TableHead><TableHead>Activity</TableHead><TableHead>Priority</TableHead><TableHead>Officer</TableHead>
                  <TableHead className="text-right">Days</TableHead><TableHead>Due</TableHead><TableHead>Status</TableHead><TableHead className="text-right">Actions</TableHead>
                </TableRow></TableHeader>
                <TableBody>
                  {rows.map((r) => {
                    const done = ['COMPLETED', 'CANCELLED'].includes(r.status);
                    return (
                      <TableRow key={r.item_id} data-testid={`activity-${r.entity_name}`}>
                        <TableCell className="font-medium">{r.entity_name ?? r.title}</TableCell>
                        <TableCell>{engagementLabel(r.engagement_type)}</TableCell>
                        <TableCell>{PRIORITY_LABEL[r.priority as PlanPriority] ?? '—'}</TableCell>
                        <TableCell>{person(r.owner_id)}</TableCell>
                        <TableCell className="text-right font-mono">{Number(r.planned_days ?? 0)}</TableCell>
                        <TableCell>{r.due_date ? formatDate(r.due_date) : '—'}
                          {r.original_due_date && r.original_due_date !== r.due_date ? <div className="text-xs text-muted-foreground">deferred from {formatDate(r.original_due_date)}</div> : null}</TableCell>
                        <TableCell><Badge variant={r.bucket === 'OVERDUE' ? 'destructive' : 'outline'}>{r.status === 'IN_PROGRESS' && r.bucket !== 'OVERDUE' ? 'In progress' : BUCKET_LABEL[r.bucket] ?? humanise(r.status)}</Badge></TableCell>
                        <TableCell className="text-right space-x-1 whitespace-nowrap">
                          {r.examination_id && <Button asChild size="sm" variant="ghost"><Link to={`/supervision/examinations/${r.examination_id}`}>Open examination</Link></Button>}
                          {!done && !closed && <>
                            <GuardedButton module="prudential_supervision" action="record_camels_assessment" size="sm" variant="ghost" aria-label={`Reassign ${r.entity_name}`} onClick={() => open({ kind: 'REASSIGN', item: r })}>Reassign</GuardedButton>
                            <GuardedButton module="prudential_supervision" action="record_camels_assessment" size="sm" variant="ghost" aria-label={`Defer ${r.entity_name}`} onClick={() => open({ kind: 'DEFER', item: r })}>Defer</GuardedButton>
                          </>}
                          {/* Parked 2026-12-22: shown once the server routine examination_create_from_plan exists (see roadmap.md). */}
                          {EXAM_FROM_PLAN_READY && !done && started && !r.examination_id && r.entity_id && (
                            <GuardedButton module="prudential_supervision" action="manage_examination" size="sm" variant="ghost" aria-label={`Open examination for ${r.entity_name}`} onClick={() => open({ kind: 'EXAM', item: r })}>Start examination</GuardedButton>
                          )}
                          {!done && started && (
                            <GuardedButton module="prudential_supervision" action="record_camels_assessment" size="sm" variant="ghost" aria-label={`Complete ${r.entity_name}`} onClick={() => open({ kind: 'COMPLETE', item: r })}>Complete</GuardedButton>
                          )}
                        </TableCell>
                      </TableRow>
                    );
                  })}
                </TableBody>
              </Table>
            )}
          {workload.length > 0 && (
            <div className="mt-4" data-testid="plan-workload">
              <p className="text-sm font-medium">Officer workload</p>
              <Table>
                <TableHeader><TableRow><TableHead>Officer</TableHead><TableHead className="text-right">Activities</TableHead><TableHead className="text-right">Open</TableHead><TableHead className="text-right">Overdue</TableHead><TableHead className="text-right">Planned days</TableHead></TableRow></TableHeader>
                <TableBody>{workload.map((w) => (
                  <TableRow key={w.owner_id}><TableCell>{w.owner_name}</TableCell><TableCell className="text-right">{w.activities}</TableCell><TableCell className="text-right">{w.open}</TableCell><TableCell className="text-right">{w.overdue}</TableCell><TableCell className="text-right font-mono">{w.planned_days}</TableCell></TableRow>
                ))}</TableBody>
              </Table>
            </div>
          )}
        </CardContent>
      </Card>

      {(changes.data ?? []).length > 0 && (
        <Card className="mt-4">
          <CardHeader><CardTitle className="text-base">Plan changes</CardTitle></CardHeader>
          <CardContent>
            <Table data-testid="plan-changes">
              <TableHeader><TableRow><TableHead>Change</TableHead><TableHead>Applies to</TableHead><TableHead>From → to</TableHead><TableHead>Reason</TableHead><TableHead>Requested by</TableHead><TableHead>Status</TableHead><TableHead className="text-right">Decision</TableHead></TableRow></TableHeader>
              <TableBody>
                {(changes.data ?? []).map((c) => (
                  <TableRow key={c.id}>
                    <TableCell>{c.change_type === 'REASSIGN' ? 'Reassign officer' : c.change_type === 'DEFER' ? 'Defer activity' : 'Amend scope'}</TableCell>
                    <TableCell>{itemTitle(c.item_id)}</TableCell>
                    <TableCell className="max-w-xs text-sm">{describeChange(c)}</TableCell>
                    <TableCell className="max-w-xs text-sm text-muted-foreground">{c.reason}</TableCell>
                    <TableCell className="text-sm">{person(c.requested_by)}<div className="text-xs text-muted-foreground">{formatDate(c.requested_at)}</div></TableCell>
                    <TableCell><Badge variant="outline">{c.status === 'PENDING' ? 'Waiting for approval' : c.status === 'APPROVED' ? 'Approved' : 'Rejected'}</Badge>
                      {c.decided_by ? <div className="text-xs text-muted-foreground">by {person(c.decided_by)}</div> : null}</TableCell>
                    <TableCell className="text-right space-x-1 whitespace-nowrap">
                      {c.status === 'PENDING' && <>
                        <GuardedButton module="prudential_supervision" action="workflow_action" size="sm" variant="outline" onClick={() => open({ kind: 'DECIDE', change: c, decision: 'approve' })}>Approve change</GuardedButton>
                        <GuardedButton module="prudential_supervision" action="workflow_action" size="sm" variant="ghost" onClick={() => open({ kind: 'DECIDE', change: c, decision: 'reject' })}>Reject change</GuardedButton>
                      </>}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </CardContent>
        </Card>
      )}

      <Dialog open={!!dlg} onOpenChange={(o) => { if (!o && !saving) setDlg(null); }}>
        <DialogContent>
          <DialogHeader><DialogTitle>{title}</DialogTitle></DialogHeader>
          <div className="space-y-3">
            {dlg?.kind === 'REASSIGN' && (
              <div><Label>New officer <span className="text-destructive">*</span></Label>
                <Select value={value || 'none'} onValueChange={(v) => setValue(v === 'none' ? '' : v)}>
                  <SelectTrigger aria-label="New officer"><SelectValue placeholder="Choose officer" /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="none">Choose officer</SelectItem>
                    {(officers.data ?? []).filter((o) => o.user_id !== dlg.item.owner_id).map((o) => <SelectItem key={o.user_id} value={o.user_id}>{o.full_name}</SelectItem>)}
                  </SelectContent>
                </Select>
                <p className="mt-1 text-xs text-muted-foreground">Currently assigned to {person(dlg.item.owner_id)}.</p></div>
            )}
            {dlg?.kind === 'DEFER' && (
              <div><Label htmlFor="plan-new-due">New due date <span className="text-destructive">*</span></Label>
                <Input id="plan-new-due" type="date" value={value} onChange={(e) => setValue(e.target.value)} />
                <p className="mt-1 text-xs text-muted-foreground">Currently due {dlg.item.due_date ? formatDate(dlg.item.due_date) : '—'}.</p></div>
            )}
            {dlg?.kind === 'SCOPE' && (
              <div><Label htmlFor="plan-new-scope">Amended scope <span className="text-destructive">*</span></Label>
                <Textarea id="plan-new-scope" rows={3} value={value} onChange={(e) => setValue(e.target.value)} />
                <p className="mt-1 text-xs text-muted-foreground">Current scope: {plan.scope || 'not recorded'}</p></div>
            )}
            {dlg?.kind === 'EXAM' && (
              <>
                <p className="text-sm text-muted-foreground">{engagementLabel(dlg.item.engagement_type)} of {dlg.item.entity_name}. The examination starts at the planned stage and is linked to this plan.</p>
                <div><Label>Lead examiner <span className="text-destructive">*</span></Label>
                  <Select value={exam.lead || 'none'} onValueChange={(v) => setExam({ ...exam, lead: v === 'none' ? '' : v })}>
                    <SelectTrigger aria-label="Lead examiner"><SelectValue placeholder="Choose lead examiner" /></SelectTrigger>
                    <SelectContent>
                      <SelectItem value="none">Choose lead examiner</SelectItem>
                      {(officers.data ?? []).map((o) => <SelectItem key={o.user_id} value={o.user_id}>{o.full_name}</SelectItem>)}
                    </SelectContent>
                  </Select></div>
                <div className="grid grid-cols-2 gap-3">
                  <div><Label htmlFor="ex-ps">Period under review from</Label><Input id="ex-ps" type="date" value={exam.pStart} onChange={(e) => setExam({ ...exam, pStart: e.target.value })} /></div>
                  <div><Label htmlFor="ex-pe">Period under review to</Label><Input id="ex-pe" type="date" value={exam.pEnd} onChange={(e) => setExam({ ...exam, pEnd: e.target.value })} /></div>
                  <div><Label htmlFor="ex-fs">Planned start</Label><Input id="ex-fs" type="date" value={exam.start} onChange={(e) => setExam({ ...exam, start: e.target.value })} /></div>
                  <div><Label htmlFor="ex-fe">Planned end</Label><Input id="ex-fe" type="date" value={exam.end} onChange={(e) => setExam({ ...exam, end: e.target.value })} /></div>
                </div>
              </>
            )}
            {dlg && dlg.kind !== 'EXAM' && (
              <div><Label htmlFor="plan-change-reason">{dlg.kind === 'COMPLETE' ? 'Outcome' : 'Reason'}{dlg.kind === 'DECIDE' && dlg.decision === 'approve' ? ' (optional)' : <span className="text-destructive"> *</span>}</Label>
                <Textarea id="plan-change-reason" rows={3} value={reason} onChange={(e) => setReason(e.target.value)} /></div>
            )}
          </div>
          <DialogFooter>
            <Button variant="outline" disabled={saving} onClick={() => setDlg(null)}>Cancel</Button>
            <Button disabled={saving} onClick={run}>{saving ? 'Saving…' : 'Confirm'}</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </>
  );
}
