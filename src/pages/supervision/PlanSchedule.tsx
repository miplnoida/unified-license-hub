/**
 * Calendar and follow-up of planned supervisory activities. Reads the server
 * view `supervisory_plan_schedule`, which decides what is overdue and which
 * plans the caller may see.
 */
import { useMemo } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Switch } from '@/components/ui/switch';
import { Label } from '@/components/ui/label';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { ArrowLeft } from 'lucide-react';
import { formatDate, formatDateTime } from '@/lib/datetime';
import { engagementLabel } from '@/lib/supervisoryEngagement';
import { fetchProfileNames } from '@/lib/profileNames';

const sb = supabase as any;
const TABS = ['SCHEDULED', 'OVERDUE', 'COMPLETED', 'ALL'] as const;
const TAB_LABEL: Record<string, string> = { SCHEDULED: 'Scheduled', OVERDUE: 'Overdue', COMPLETED: 'Completed', ALL: 'All' };
const monthOf = (d?: string | null) => (d ? d.slice(0, 7) : 'No due date');

export default function PlanSchedule() {
  const { user } = useAuth();
  const [params, setParams] = useSearchParams();
  const tab = (TABS as readonly string[]).includes(params.get('view') ?? '') ? params.get('view')! : 'SCHEDULED';
  const mine = params.get('mine') === '1';
  const setParam = (k: string, v: string | null) => setParams((p) => { const n = new URLSearchParams(p); if (v) n.set(k, v); else n.delete(k); return n; }, { replace: true });

  const schedule = useQuery({
    queryKey: ['plan-schedule', 'all'],
    queryFn: async () => {
      const { data, error } = await sb.from('supervisory_plan_schedule').select('*').in('plan_status', ['APPROVED', 'ACTIVE', 'COMPLETED'])
        .order('due_date').order('item_id').limit(1000);
      if (error) throw error;
      return (data ?? []) as any[];
    },
  });
  const ownerIds = useMemo(() => [...new Set((schedule.data ?? []).map((r) => r.owner_id).filter(Boolean))].sort(), [schedule.data]);
  const names = useQuery({
    queryKey: ['plan-schedule-people', ownerIds.join(',')],
    enabled: ownerIds.length > 0,
    queryFn: async () => new Map((await fetchProfileNames(ownerIds)).data.map((p) => [p.id, p.full_name || p.email || 'Officer'])),
  });
  const notices = useQuery({
    queryKey: ['plan-notices', user?.id],
    enabled: !!user?.id,
    queryFn: async () => {
      const { data, error } = await sb.from('notifications').select('id, title, message, created_at, entity_id')
        .eq('user_id', user!.id).eq('entity_type', 'supervisory_plan').order('created_at', { ascending: false }).limit(50);
      if (error) throw error;
      return (data ?? []) as any[];
    },
  });

  const all = (schedule.data ?? []).filter((r) => r.bucket !== 'CANCELLED').filter((r) => !mine || r.owner_id === user?.id);
  const counts = { SCHEDULED: 0, OVERDUE: 0, COMPLETED: 0 } as Record<string, number>;
  all.forEach((r) => { counts[r.bucket] = (counts[r.bucket] ?? 0) + 1; });
  const shown = tab === 'ALL' ? all : all.filter((r) => r.bucket === tab);
  const months = [...new Set(shown.map((r) => monthOf(r.due_date)))];

  return (
    <DashboardLayout>
      <Button asChild variant="ghost" size="sm" className="mb-2">
        <Link to="/supervision/plans"><ArrowLeft className="mr-1 h-4 w-4" />Supervisory plans</Link>
      </Button>
      <PageHeader title="Supervisory calendar and follow-up" description="Planned activities of approved plans, by due date, with the officer responsible." />

      <div className="mb-4 grid grid-cols-2 gap-3 md:grid-cols-4" data-testid="schedule-counts">
        {(['SCHEDULED', 'OVERDUE', 'COMPLETED'] as const).map((k) => (
          <Card key={k}><CardContent className="p-4"><div className="text-xs text-muted-foreground">{TAB_LABEL[k]}</div>
            <div className={`text-2xl font-semibold ${k === 'OVERDUE' && counts[k] ? 'text-destructive' : ''}`} data-testid={`count-${k}`}>{counts[k] ?? 0}</div></CardContent></Card>
        ))}
        <Card><CardContent className="p-4"><div className="text-xs text-muted-foreground">Total</div><div className="text-2xl font-semibold" data-testid="count-ALL">{all.length}</div></CardContent></Card>
      </div>

      <Card>
        <CardHeader className="flex flex-row items-center justify-between gap-4">
          <Tabs value={tab} onValueChange={(v) => setParam('view', v === 'SCHEDULED' ? null : v)}>
            <TabsList>{TABS.map((t) => <TabsTrigger key={t} value={t}>{TAB_LABEL[t]}</TabsTrigger>)}</TabsList>
          </Tabs>
          <div className="flex items-center gap-2">
            <Switch id="schedule-mine" checked={mine} onCheckedChange={(v) => setParam('mine', v ? '1' : null)} />
            <Label htmlFor="schedule-mine">My activities only</Label>
          </div>
        </CardHeader>
        <CardContent>
          {schedule.isLoading ? <p className="text-sm text-muted-foreground">Loading…</p>
            : schedule.isError ? <p className="text-sm text-destructive">The calendar could not be loaded.</p>
            : shown.length === 0 ? <p className="text-sm text-muted-foreground">No activities in this view.</p>
            : months.map((m) => (
              <div key={m} className="mb-5">
                <p className="mb-1 text-sm font-medium">{m}</p>
                <Table>
                  <TableHeader><TableRow><TableHead className="w-32">Due</TableHead><TableHead>Institution</TableHead><TableHead>Activity</TableHead><TableHead>Officer</TableHead><TableHead>Plan</TableHead><TableHead>Status</TableHead></TableRow></TableHeader>
                  <TableBody>
                    {shown.filter((r) => monthOf(r.due_date) === m).map((r) => (
                      <TableRow key={r.item_id} data-testid={`schedule-${r.entity_name}`}>
                        <TableCell>{r.due_date ? formatDate(r.due_date) : '—'}</TableCell>
                        <TableCell className="font-medium">{r.entity_name ?? r.title}</TableCell>
                        <TableCell>{engagementLabel(r.engagement_type)}
                          {r.examination_id ? <Link className="ml-2 text-xs text-primary hover:underline" to={`/supervision/examinations/${r.examination_id}`}>Examination</Link> : null}</TableCell>
                        <TableCell>{r.owner_id ? names.data?.get(r.owner_id) ?? 'Officer' : 'Not assigned'}</TableCell>
                        <TableCell><Link className="font-mono text-xs text-primary hover:underline" to={`/supervision/plans/${r.plan_id}`}>{r.plan_reference}</Link></TableCell>
                        <TableCell><Badge variant={r.bucket === 'OVERDUE' ? 'destructive' : 'outline'}>{r.bucket === 'OVERDUE' ? 'Overdue' : r.bucket === 'COMPLETED' ? 'Completed' : r.status === 'IN_PROGRESS' ? 'In progress' : 'Scheduled'}</Badge></TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </div>
            ))}
        </CardContent>
      </Card>

      <Card className="mt-4">
        <CardHeader>
          <CardTitle className="text-base">Notices sent to you about plans</CardTitle>
          <CardDescription>In-app notices raised when an activity was assigned to you, reassigned or deferred.</CardDescription>
        </CardHeader>
        <CardContent>
          {notices.isError ? <p className="text-sm text-destructive">Notices could not be loaded.</p>
            : !(notices.data ?? []).length ? <p className="text-sm text-muted-foreground">No plan notices for you.</p> : (
              <ul className="space-y-2" data-testid="plan-notices">
                {(notices.data ?? []).map((n) => (
                  <li key={n.id} className="border-l-2 border-border pl-3 text-sm">
                    <div className="font-medium">{n.title}</div>
                    <div className="text-muted-foreground">{n.message}</div>
                    <div className="text-xs text-muted-foreground">{formatDateTime(n.created_at)}{n.entity_id ? <> · <Link className="text-primary hover:underline" to={`/supervision/plans/${n.entity_id}`}>Open plan</Link></> : null}</div>
                  </li>
                ))}
              </ul>
            )}
        </CardContent>
      </Card>
    </DashboardLayout>
  );
}
