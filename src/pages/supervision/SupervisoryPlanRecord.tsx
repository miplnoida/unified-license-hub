/**
 * One canonical supervisory plan (`supervisory_plan`) with its history.
 * Lifecycle changes go only through the governed plan decision operation,
 * which decides authority and separation of duties; RLS decides whether the
 * caller may read the plan.
 */
import { useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Skeleton } from '@/components/ui/skeleton';
import { ArrowLeft } from 'lucide-react';
import { formatDate } from '@/lib/datetime';
import { Textarea } from '@/components/ui/textarea';
import { Label } from '@/components/ui/label';
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { supervisoryPlanDecision } from '@/lib/prudentialGovernedOps';
import { PlanActivitiesPanel } from '@/components/supervision/PlanActivitiesPanel';
import { useCan } from '@/hooks/useCan';
import { useAuth } from '@/contexts/AuthContext';
import { planDecisionsFor, describePlanDecisionRefusal, type PlanDecision } from '@/lib/supervisoryPlanDecisions';

const sb = supabase as any;
const humanise = (s?: string | null) => (s ? s.replace(/_/g, ' ').toLowerCase().replace(/\b\w/g, c => c.toUpperCase()) : '—');

function Row({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div>
      <p className="text-xs uppercase tracking-wide text-muted-foreground">{label}</p>
      <div className="mt-0.5 text-sm">{children || <span className="text-muted-foreground">Not recorded</span>}</div>
    </div>
  );
}

export default function SupervisoryPlanRecord() {
  const { id } = useParams<{ id: string }>();
  const { data, isLoading } = useQuery({
    queryKey: ['canonical-supervisory-plan', id],
    enabled: !!id,
    queryFn: async () => {
      const { data: plan, error } = await sb.from('supervisory_plan').select('*').eq('id', id).maybeSingle();
      if (error) throw error;
      if (!plan) return null;
      const { data: ls } = plan.entity_ids?.length
        ? await sb.from('licensees').select('id, name').in('id', plan.entity_ids)
        : { data: [] };
      const { data: ev } = await sb
        .from('supervisory_plan_event')
        .select('id, event_type, from_status, to_status, rationale, created_at, actor_id')
        .eq('plan_id', id)
        .order('created_at', { ascending: true });
      return { plan, entities: (ls ?? []) as any[], events: (ev ?? []) as any[] };
    },
  });
  const queryClient = useQueryClient();
  // Mirrors supervisory_plan_lifecycle: approval authority, and never the person who prepared or submitted the plan.
  const { user } = useAuth();
  const approveSpine = useCan('supervisory_spine', 'approve');
  const approvePrudential = useCan('prudential_supervision', 'workflow_action');
  const approveConduct = useCan('market_conduct', 'approve');
  const approveAml = useCan('aml_supervision', 'approve');
  const canApprovePlan = (plan: any) => (approveSpine || approvePrudential || approveConduct || approveAml)
    && !!user?.id && plan?.submitted_by !== user.id && plan?.created_by !== user.id;
  const [pending, setPending] = useState<PlanDecision | null>(null);
  const [reason, setReason] = useState('');
  const [saving, setSaving] = useState(false);

  const decide = async () => {
    if (!pending || !id) return;
    if (pending.reasonRequired && reason.trim().length < 10) {
      toast.error('Please give a reason of at least 10 characters.');
      return;
    }
    setSaving(true);
    try {
      // Governed operation: authority, separation of duties and audit are enforced server-side.
      await supervisoryPlanDecision(id, pending.decision, reason.trim() || null);
      toast.success(pending.done);
      setPending(null);
      setReason('');
      await queryClient.invalidateQueries({ queryKey: ['canonical-supervisory-plan', id] });
      await queryClient.invalidateQueries({ queryKey: ['canonical-supervisory-plans'] });
    } catch (e: any) {
      toast.error(describePlanDecisionRefusal(e?.message));
    } finally {
      setSaving(false);
    }
  };

  return (
    <DashboardLayout>
      <Button data-rbac="prudential_supervision.view" asChild variant="ghost" size="sm" className="mb-2">
        <Link to="/supervision/plans"><ArrowLeft className="mr-1 h-4 w-4" />Supervisory plans</Link>
      </Button>
      {isLoading ? (
        <Skeleton className="h-64 w-full" />
      ) : !data ? (
        <Card><CardContent className="p-6 text-sm text-muted-foreground">This plan does not exist, or you are not authorised to see it.</CardContent></Card>
      ) : (
        <>
          <PageHeader title={data.plan.title} description={data.plan.reference} />
          <Card>
            <CardHeader>
              <div className="flex flex-wrap gap-2">
                <Badge variant="outline">{humanise(data.plan.status)}</Badge>
                <Badge variant="outline">{humanise(data.plan.priority)} priority</Badge>
                <Badge variant="outline">{humanise(data.plan.domain_code)}</Badge>
              </div>
              <CardTitle className="text-base sr-only">Plan</CardTitle>
            </CardHeader>
            <CardContent className="grid gap-4 md:grid-cols-2">
              <Row label="Entity">{data.entities.map(e => (
                <Link key={e.id} className="text-primary hover:underline mr-2" to={`/entities/${e.id}`}>{e.name}</Link>
              ))}</Row>
              <Row label="Period">{[humanise(data.plan.planning_period), data.plan.period_label].filter(Boolean).join(' · ')}</Row>
              <Row label="Start">{data.plan.start_date ? formatDate(data.plan.start_date) : null}</Row>
              <Row label="Target completion">{data.plan.target_completion ? formatDate(data.plan.target_completion) : null}</Row>
              <Row label="Objective">{data.plan.objective}</Row>
              <Row label="Scope">{data.plan.scope}</Row>
              <Row label="Factual basis">{data.plan.factual_basis}</Row>
            </CardContent>
          </Card>

          <PlanActivitiesPanel plan={data.plan} />

          {planDecisionsFor(data.plan.status).length > 0 && (
            <Card className="mt-4">
              <CardHeader><CardTitle className="text-base">Next step</CardTitle></CardHeader>
              <CardContent className="flex flex-wrap gap-2">
                {planDecisionsFor(data.plan.status).filter(d => d.decision !== 'approve' || canApprovePlan(data.plan)).map(d => (
                  <Button
                    key={d.decision}
                    data-rbac={d.decision === 'approve' ? 'prudential_supervision.workflow_action' : 'prudential_supervision.record_camels_assessment'}
                    variant={d.primary ? 'default' : 'outline'}
                    size="sm"
                    onClick={() => { setReason(''); setPending(d); }}
                  >
                    {d.label}
                  </Button>
                ))}
              </CardContent>
            </Card>
          )}

          <Card className="mt-4">
            <CardHeader><CardTitle className="text-base">History</CardTitle></CardHeader>
            <CardContent>
              {data.events.length === 0 ? (
                <p className="text-sm text-muted-foreground">No history is visible to you for this plan.</p>
              ) : (
                <ul className="space-y-3">
                  {data.events.map((ev: any) => (
                    <li key={ev.id} className="border-l-2 border-border pl-3 text-sm">
                      <div className="font-medium">
                        {humanise(ev.event_type)}{ev.to_status ? ` · ${humanise(ev.to_status)}` : ''}
                      </div>
                      <div className="text-xs text-muted-foreground">{formatDate(ev.created_at)}</div>
                      {ev.rationale && <p className="mt-1 text-muted-foreground">{ev.rationale}</p>}
                    </li>
                  ))}
                </ul>
              )}
            </CardContent>
          </Card>

          <Dialog open={!!pending} onOpenChange={(o) => { if (!o && !saving) setPending(null); }}>
            <DialogContent>
              <DialogHeader><DialogTitle>{pending?.label}</DialogTitle></DialogHeader>
              <div className="space-y-2">
                <Label htmlFor="plan-decision-reason">Reason{pending?.reasonRequired ? ' *' : ' (optional)'}</Label>
                <Textarea id="plan-decision-reason" value={reason} onChange={(e) => setReason(e.target.value)} rows={4} />
              </div>
              <DialogFooter>
                <Button data-rbac="prudential_supervision.view" variant="outline" onClick={() => setPending(null)} disabled={saving}>Cancel</Button>
                <Button data-rbac="prudential_supervision.record_camels_assessment" onClick={decide} disabled={saving}>{saving ? 'Saving…' : 'Confirm'}</Button>
              </DialogFooter>
            </DialogContent>
          </Dialog>
        </>
      )}
    </DashboardLayout>
  );
}
