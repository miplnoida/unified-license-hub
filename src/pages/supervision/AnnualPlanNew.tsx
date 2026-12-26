/**
 * Build a risk-based annual supervisory plan from published risk ratings.
 * The server routine `supervisory_annual_plan_create` decides authority,
 * institution scope, rating availability and officer eligibility.
 */
import { useMemo, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Checkbox } from '@/components/ui/checkbox';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Textarea } from '@/components/ui/textarea';
import { ArrowLeft, Loader2 } from 'lucide-react';
import { CANONICAL_ENGAGEMENT_TYPES } from '@/lib/supervisoryEngagement';
import {
  PRIORITY_LABEL, describeAnnualPlanRefusal, planWorkload, priorityForRating, suggestedEngagement,
  validateAnnualPlanDraft, type DraftActivity,
} from '@/lib/annualPlan';

const sb = supabase as any;
const nextYear = String(new Date().getFullYear() + 1);

interface Rated { entity_id: string; entity_name: string; rating: string; version_number: number; published_at: string | null }
interface Officer { user_id: string; full_name: string }
type Row = { included: boolean; engagement_type: string; owner_id: string; planned_days: string; due_date: string };

export default function AnnualPlanNew() {
  const navigate = useNavigate();
  const [year, setYear] = useState(nextYear);
  const [title, setTitle] = useState(`Annual supervisory plan ${nextYear}`);
  const [objective, setObjective] = useState('');
  const [scope, setScope] = useState('');
  const [startDate, setStartDate] = useState(`${nextYear}-01-01`);
  const [targetCompletion, setTargetCompletion] = useState(`${nextYear}-12-31`);
  const [rows, setRows] = useState<Record<string, Row>>({});
  const [errors, setErrors] = useState<string[]>([]);
  const [saving, setSaving] = useState(false);

  const rated = useQuery({
    queryKey: ['annual-plan-rated-institutions'],
    queryFn: async (): Promise<Rated[]> => {
      const { data, error } = await sb.from('prudential_risk_of_record')
        .select('entity_id, overall_rating, version_number, published_at')
        .eq('is_current', true).order('entity_id').limit(1000);
      if (error) throw error;
      const ids = (data ?? []).map((r: any) => r.entity_id);
      if (!ids.length) return [];
      const { data: ls, error: lErr } = await sb.from('licensees').select('id, name').in('id', ids);
      if (lErr) throw lErr;
      const names = new Map<string, string>((ls ?? []).map((l: any) => [l.id, l.name]));
      return (data ?? [])
        // A record can be published without an overall rating; it cannot drive a risk-based plan.
        .filter((r: any) => names.has(r.entity_id) && !!r.overall_rating)
        .map((r: any) => ({ entity_id: r.entity_id, entity_name: names.get(r.entity_id)!, rating: r.overall_rating, version_number: r.version_number, published_at: r.published_at }))
        .sort((a: Rated, b: Rated) => b.rating.localeCompare(a.rating) || a.entity_name.localeCompare(b.entity_name));
    },
  });

  const includedIds = useMemo(() => Object.keys(rows).filter((k) => rows[k].included).sort(), [rows]);
  const officers = useQuery({
    queryKey: ['annual-plan-officers', includedIds.join(',')],
    enabled: includedIds.length > 0,
    queryFn: async () => {
      const out: Record<string, Officer[]> = {};
      await Promise.all(includedIds.map(async (id) => {
        const { data, error } = await sb.rpc('supervisory_plan_eligible_officers', { _entity_id: id });
        if (error) throw error;
        out[id] = (data ?? []) as Officer[];
      }));
      return out;
    },
  });

  const rowFor = (r: Rated): Row => rows[r.entity_id] ?? {
    included: false, engagement_type: suggestedEngagement(priorityForRating(r.rating)), owner_id: '', planned_days: '', due_date: '',
  };
  const patch = (r: Rated, p: Partial<Row>) => setRows((s) => ({ ...s, [r.entity_id]: { ...rowFor(r), ...p } }));

  const activities: DraftActivity[] = (rated.data ?? []).filter((r) => rowFor(r).included).map((r) => {
    const row = rowFor(r);
    return { entity_id: r.entity_id, entity_name: r.entity_name, engagement_type: row.engagement_type, owner_id: row.owner_id, planned_days: row.planned_days, due_date: row.due_date };
  });
  const officerName = (entityId: string, id: string) => officers.data?.[entityId]?.find((o) => o.user_id === id)?.full_name ?? 'Not assigned';
  const workload = planWorkload(activities.map((a) => ({ owner_id: a.owner_id || null, owner_name: a.owner_id ? officerName(a.entity_id, a.owner_id) : null, planned_days: a.planned_days, status: 'PENDING' })));
  const totalDays = activities.reduce((s, a) => s + (Number(a.planned_days) || 0), 0);

  const create = async () => {
    const found = validateAnnualPlanDraft({ periodLabel: year, title, objective, startDate, targetCompletion, activities });
    setErrors(found);
    if (found.length) return;
    setSaving(true);
    try {
      const { data, error } = await sb.rpc('supervisory_annual_plan_create', {
        _period_label: year.trim(), _title: title.trim(), _objective: objective.trim(), _scope: scope.trim() || null,
        _start_date: startDate, _target_completion: targetCompletion,
        _activities: activities.map((a) => ({ entity_id: a.entity_id, engagement_type: a.engagement_type, owner_id: a.owner_id, planned_days: Number(a.planned_days), due_date: a.due_date })),
      });
      if (error) throw error;
      toast.success(`Annual plan ${data?.reference ?? ''} created`.replace('  ', ' '));
      navigate(`/supervision/plans/${data.id}`);
    } catch (e: any) {
      setErrors([describeAnnualPlanRefusal(e?.message)]);
    } finally {
      setSaving(false);
    }
  };

  return (
    <DashboardLayout>
      <Button asChild variant="ghost" size="sm" className="mb-2">
        <Link to="/supervision/plans"><ArrowLeft className="mr-1 h-4 w-4" />Supervisory plans</Link>
      </Button>
      <PageHeader title="New annual supervisory plan" description="Plan the year's supervisory activities from the published risk ratings of the institutions you are responsible for." />

      <Card className="mb-4">
        <CardHeader><CardTitle className="text-base">Plan</CardTitle></CardHeader>
        <CardContent className="grid gap-4 md:grid-cols-2">
          <div><Label htmlFor="ap-year">Plan year <span className="text-destructive">*</span></Label>
            <Input id="ap-year" inputMode="numeric" maxLength={4} value={year} onChange={(e) => setYear(e.target.value.replace(/\D/g, ''))} /></div>
          <div><Label htmlFor="ap-title">Title <span className="text-destructive">*</span></Label>
            <Input id="ap-title" value={title} onChange={(e) => setTitle(e.target.value)} /></div>
          <div><Label htmlFor="ap-start">Start date <span className="text-destructive">*</span></Label>
            <Input id="ap-start" type="date" value={startDate} onChange={(e) => setStartDate(e.target.value)} /></div>
          <div><Label htmlFor="ap-end">Target completion <span className="text-destructive">*</span></Label>
            <Input id="ap-end" type="date" value={targetCompletion} onChange={(e) => setTargetCompletion(e.target.value)} /></div>
          <div className="md:col-span-2"><Label htmlFor="ap-objective">Supervisory objective <span className="text-destructive">*</span></Label>
            <Textarea id="ap-objective" rows={2} value={objective} onChange={(e) => setObjective(e.target.value)} /></div>
          <div className="md:col-span-2"><Label htmlFor="ap-scope">Scope</Label>
            <Textarea id="ap-scope" rows={2} value={scope} onChange={(e) => setScope(e.target.value)} /></div>
        </CardContent>
      </Card>

      <Card className="mb-4">
        <CardHeader>
          <CardTitle className="text-base">Institutions and planned activities</CardTitle>
          <CardDescription>Only institutions with a published risk rating can be planned. Priority follows the rating: 4–5 high, 3 planned, 1–2 monitor.</CardDescription>
        </CardHeader>
        <CardContent>
          {rated.isLoading ? <p className="text-sm text-muted-foreground"><Loader2 className="mr-2 inline h-4 w-4 animate-spin" />Loading published risk ratings…</p>
            : rated.isError ? <p className="text-sm text-destructive">Published risk ratings could not be loaded.</p>
            : !rated.data?.length ? <p className="text-sm text-muted-foreground">No institution you are responsible for has a published risk rating yet.</p>
            : (
              <Table>
                <TableHeader><TableRow>
                  <TableHead className="w-10">Plan</TableHead><TableHead>Institution</TableHead><TableHead>Published rating</TableHead>
                  <TableHead>Priority</TableHead><TableHead>Activity</TableHead><TableHead>Assigned officer</TableHead>
                  <TableHead className="w-28">Planned days</TableHead><TableHead className="w-40">Due date</TableHead>
                </TableRow></TableHeader>
                <TableBody>
                  {rated.data.map((r) => {
                    const row = rowFor(r);
                    const priority = priorityForRating(r.rating);
                    const list = officers.data?.[r.entity_id] ?? [];
                    return (
                      <TableRow key={r.entity_id} data-testid={`plan-row-${r.entity_name}`}>
                        <TableCell><Checkbox aria-label={`Include ${r.entity_name}`} checked={row.included} onCheckedChange={(v) => patch(r, { included: v === true })} /></TableCell>
                        <TableCell className="font-medium">{r.entity_name}</TableCell>
                        <TableCell>{r.rating} <span className="text-xs text-muted-foreground">v{r.version_number}</span></TableCell>
                        <TableCell>{priority ? <Badge variant="outline">{PRIORITY_LABEL[priority]}</Badge> : '—'}</TableCell>
                        <TableCell>
                          <Select value={row.engagement_type} disabled={!row.included} onValueChange={(v) => patch(r, { engagement_type: v })}>
                            <SelectTrigger aria-label={`Activity for ${r.entity_name}`}><SelectValue /></SelectTrigger>
                            <SelectContent>{CANONICAL_ENGAGEMENT_TYPES.map((e) => <SelectItem key={e.value} value={e.value}>{e.label}</SelectItem>)}</SelectContent>
                          </Select>
                        </TableCell>
                        <TableCell>
                          <Select value={row.owner_id || 'none'} disabled={!row.included} onValueChange={(v) => patch(r, { owner_id: v === 'none' ? '' : v })}>
                            <SelectTrigger aria-label={`Officer for ${r.entity_name}`}><SelectValue placeholder="Choose officer" /></SelectTrigger>
                            <SelectContent>
                              <SelectItem value="none">Choose officer</SelectItem>
                              {list.map((o) => <SelectItem key={o.user_id} value={o.user_id}>{o.full_name}</SelectItem>)}
                            </SelectContent>
                          </Select>
                        </TableCell>
                        <TableCell><Input aria-label={`Planned days for ${r.entity_name}`} type="number" min={1} max={365} disabled={!row.included} value={row.planned_days} onChange={(e) => patch(r, { planned_days: e.target.value })} /></TableCell>
                        <TableCell><Input aria-label={`Due date for ${r.entity_name}`} type="date" disabled={!row.included} value={row.due_date} onChange={(e) => patch(r, { due_date: e.target.value })} /></TableCell>
                      </TableRow>
                    );
                  })}
                </TableBody>
              </Table>
            )}
        </CardContent>
      </Card>

      <Card className="mb-4">
        <CardHeader><CardTitle className="text-base">Resources</CardTitle></CardHeader>
        <CardContent>
          <p className="text-sm" data-testid="plan-total-days">Total planned days: <span className="font-mono font-medium">{totalDays}</span> across {activities.length} activit{activities.length === 1 ? 'y' : 'ies'}</p>
          {workload.length > 0 && (
            <ul className="mt-2 space-y-1 text-sm text-muted-foreground">
              {workload.map((w) => <li key={w.owner_id}>{w.owner_name}: {w.activities} activit{w.activities === 1 ? 'y' : 'ies'}, {w.planned_days} days</li>)}
            </ul>
          )}
        </CardContent>
      </Card>

      {errors.length > 0 && (
        <div role="alert" className="mb-4 rounded-md border border-destructive/40 bg-destructive/5 p-3 text-sm text-destructive">
          <ul className="list-disc pl-5">{errors.map((e) => <li key={e}>{e}</li>)}</ul>
        </div>
      )}
      <div className="flex justify-end gap-2">
        <Button variant="outline" asChild><Link to="/supervision/plans">Cancel</Link></Button>
        <Button data-rbac="prudential_supervision.record_camels_assessment" onClick={create} disabled={saving}>
          {saving ? <><Loader2 className="mr-2 h-4 w-4 animate-spin" />Creating…</> : 'Create annual plan'}
        </Button>
      </div>
    </DashboardLayout>
  );
}
