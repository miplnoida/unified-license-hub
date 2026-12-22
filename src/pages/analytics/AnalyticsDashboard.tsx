import { useState, useEffect } from 'react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { supabase } from '@/integrations/supabase/client';
import { BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer, PieChart, Pie, Cell, LineChart, Line } from 'recharts';
import { FileText, CheckCircle, XCircle, Clock, Shield, AlertTriangle, DollarSign, Users } from 'lucide-react';

/** A figure is a number, or null when the caller's access could not read it. */
type Figure = number | null;

interface Stats {
  totalApps: Figure;
  pendingApps: Figure;
  approvedApps: Figure;
  rejectedApps: Figure;
  totalLicenses: Figure;
  totalComplaints: Figure;
  totalPayments: Figure;
  totalReturns: Figure;
}

const EMPTY: Stats = { totalApps: null, pendingApps: null, approvedApps: null, rejectedApps: null, totalLicenses: null, totalComplaints: null, totalPayments: null, totalReturns: null };

/** Exact count under the caller's own access; a refused or failed read is null, never zero. */
async function countOf(table: string, apply?: (q: any) => any): Promise<Figure> {
  try {
    let q: any = (supabase.from(table as any) as any).select('*', { count: 'exact', head: true });
    if (apply) q = apply(q);
    const { count, error } = await q;
    return error || count === null ? null : count;
  } catch {
    return null;
  }
}

const COLORS = ['hsl(222, 65%, 22%)', 'hsl(174, 62%, 47%)', 'hsl(38, 92%, 50%)', 'hsl(0, 84%, 60%)', 'hsl(262, 83%, 58%)', 'hsl(142, 71%, 45%)'];

export default function AnalyticsDashboard() {
  const [stats, setStats] = useState<Stats>(EMPTY);
  const [appsByStatus, setAppsByStatus] = useState<{ name: string; value: number }[]>([]);
  const [appsByMonth, setAppsByMonth] = useState<{ month: string; count: number }[]>([]);
  const [chartsUnavailable, setChartsUnavailable] = useState(false);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let cancelled = false;
    async function load() {
      // Chart rows are read in pages so a long list is never cut short.
      const allApps: { status: string; created_at: string }[] = [];
      let chartError = false;
      for (let offset = 0; ; offset += 1000) {
        const { data, error } = await supabase.from('applications').select('id, status, created_at').order('id').range(offset, offset + 999);
        if (error) { chartError = true; break; }
        allApps.push(...((data || []) as any[]));
        if (!data || data.length < 1000) break;
      }

      const statusCounts: Record<string, number> = {};
      const monthCounts: Record<string, number> = {};
      allApps.forEach((a) => {
        statusCounts[a.status] = (statusCounts[a.status] || 0) + 1;
        const month = String(a.created_at).slice(0, 7);
        monthCounts[month] = (monthCounts[month] || 0) + 1;
      });

      const [totalApps, pendingApps, approvedApps, rejectedApps, totalLicenses, totalComplaints, totalPayments, totalReturns] = await Promise.all([
        countOf('applications'),
        countOf('applications', (q) => q.in('status', ['submitted', 'in_progress'])),
        countOf('applications', (q) => q.eq('status', 'approved')),
        countOf('applications', (q) => q.eq('status', 'rejected')),
        countOf('licenses', (q) => q.eq('status', 'active')),
        countOf('complaints'),
        countOf('payments'),
        // EPR-01 — canonical Returns truth.
        countOf('v_return_filing_workflow_state'),
      ]);
      if (cancelled) return;
      setChartsUnavailable(chartError);
      setAppsByStatus(Object.entries(statusCounts).map(([name, value]) => ({ name, value })));
      setAppsByMonth(Object.entries(monthCounts).sort(([x], [y]) => x.localeCompare(y)).slice(-12).map(([month, count]) => ({ month, count })));
      setStats({ totalApps, pendingApps, approvedApps, rejectedApps, totalLicenses, totalComplaints, totalPayments, totalReturns });
      setLoading(false);
    }
    load();
    return () => { cancelled = true; };
  }, []);

  const statCards = [
    { title: 'Total Applications', value: stats.totalApps, icon: <FileText className="h-5 w-5" />, color: 'text-primary' },
    { title: 'Submitted / In Progress', value: stats.pendingApps, icon: <Clock className="h-5 w-5" />, color: 'text-warning' },
    { title: 'Approved', value: stats.approvedApps, icon: <CheckCircle className="h-5 w-5" />, color: 'text-success' },
    { title: 'Rejected', value: stats.rejectedApps, icon: <XCircle className="h-5 w-5" />, color: 'text-destructive' },
    { title: 'Active Licenses', value: stats.totalLicenses, icon: <Shield className="h-5 w-5" />, color: 'text-primary' },
    { title: 'Complaints', value: stats.totalComplaints, icon: <AlertTriangle className="h-5 w-5" />, color: 'text-warning' },
    { title: 'Payments', value: stats.totalPayments, icon: <DollarSign className="h-5 w-5" />, color: 'text-success' },
    { title: 'Return Filings', value: stats.totalReturns, icon: <Users className="h-5 w-5" />, color: 'text-info' },
  ];

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader title="Analytics Dashboard" description="Counts of the records your account can read. A figure your access does not cover shows as Not available." />
        {chartsUnavailable && (
          <p role="alert" className="text-sm text-destructive">The application charts could not be loaded. Please refresh the page.</p>
        )}

        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          {statCards.map(s => (
            <Card key={s.title}>
              <CardContent className="pt-6">
                <div className="flex items-center justify-between">
                  <div>
                    <p className="text-sm text-muted-foreground">{s.title}</p>
                    <p className={s.value === null && !loading ? 'text-sm font-medium text-muted-foreground mt-2' : 'text-2xl font-bold mt-1'}>{loading ? '...' : s.value === null ? 'Not available' : s.value}</p>
                  </div>
                  <div className={s.color}>{s.icon}</div>
                </div>
              </CardContent>
            </Card>
          ))}
        </div>

        <div className="grid lg:grid-cols-2 gap-6">
          <Card>
            <CardHeader><CardTitle className="text-base">Applications by Month</CardTitle></CardHeader>
            <CardContent>
              <ResponsiveContainer width="100%" height={300}>
                <BarChart data={appsByMonth}>
                  <CartesianGrid strokeDasharray="3 3" className="stroke-border" />
                  <XAxis dataKey="month" className="text-xs" />
                  <YAxis className="text-xs" />
                  <Tooltip />
                  <Bar dataKey="count" fill="hsl(222, 65%, 22%)" radius={[4, 4, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            </CardContent>
          </Card>

          <Card>
            <CardHeader><CardTitle className="text-base">Applications by Status</CardTitle></CardHeader>
            <CardContent>
              <ResponsiveContainer width="100%" height={300}>
                <PieChart>
                  <Pie data={appsByStatus} cx="50%" cy="50%" outerRadius={100} dataKey="value" label={({ name, value }) => `${name}: ${value}`}>
                    {appsByStatus.map((_, i) => <Cell key={i} fill={COLORS[i % COLORS.length]} />)}
                  </Pie>
                  <Tooltip />
                </PieChart>
              </ResponsiveContainer>
            </CardContent>
          </Card>
        </div>
      </div>
    </DashboardLayout>
  );
}
