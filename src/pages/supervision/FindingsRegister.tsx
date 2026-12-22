/**
 * Findings register: every supervisory finding the signed-in officer may read
 * (row-level rules decide that), with its status and outstanding corrective actions.
 * Read-only: every decision is taken in the finding workspace.
 */
import { useQuery } from '@tanstack/react-query';
import { Link, useSearchParams } from 'react-router-dom';
import { Badge } from '@/components/ui/badge';
import { Card, CardContent } from '@/components/ui/card';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { PageHeader } from '@/components/shared/PageHeader';
import { supabase } from '@/integrations/supabase/client';
import { formatDateOnly } from '@/lib/datetime';
import { actionCountsByFinding, isOpenFinding, type RegisterAction } from '@/lib/findingsRegister';
import { statusTone, titleCase } from '@/lib/amlLabels';

const sb = supabase as any;
const PAGE = 200;

interface Row {
  id: string; reference: string; title: string; severity: string; status: string; domain_code: string;
  entity_id: string; issued_at: string | null; closed_at: string | null; created_at: string;
}

export default function FindingsRegister() {
  const [params, setParams] = useSearchParams();
  const show = params.get('show') ?? 'open';

  const { data, isLoading, isError } = useQuery({
    queryKey: ['supervisory-findings', 'register'],
    queryFn: async () => {
      const { data: findings, error, count } = await sb.from('supervisory_finding')
        .select('id, reference, title, severity, status, domain_code, entity_id, issued_at, closed_at, created_at', { count: 'exact' })
        .order('created_at', { ascending: false }).order('id').range(0, PAGE - 1);
      if (error) throw error;
      const rows = (findings ?? []) as Row[];
      const ids = rows.map((r) => r.id);
      const entityIds = [...new Set(rows.map((r) => r.entity_id))];
      const [{ data: actions, error: aErr }, { data: entities, error: eErr }] = await Promise.all([
        ids.length ? sb.from('supervisory_remediation_action').select('finding_id, status, target_date, escalated_at').in('finding_id', ids)
          : Promise.resolve({ data: [], error: null }),
        entityIds.length ? sb.from('licensees').select('id, name').in('id', entityIds) : Promise.resolve({ data: [], error: null }),
      ]);
      if (aErr) throw aErr;
      if (eErr) throw eErr;
      const names = new Map<string, string>(((entities ?? []) as { id: string; name: string }[]).map((e) => [e.id, e.name]));
      const today = new Date().toLocaleDateString('en-CA');
      return { rows, total: count ?? rows.length, names, counts: actionCountsByFinding((actions ?? []) as RegisterAction[], today) };
    },
  });

  const rows = (data?.rows ?? []).filter((r) => (show === 'all' ? true : show === 'closed' ? !isOpenFinding(r.status) : isOpenFinding(r.status)));
  const openCount = (data?.rows ?? []).filter((r) => isOpenFinding(r.status)).length;
  const overdueCount = (data?.rows ?? []).reduce((n, r) => n + (data?.counts.get(r.id)?.overdue ?? 0), 0);

  return (
    <div className="space-y-4 p-4 sm:p-6">
      <PageHeader title="Findings register" description="Supervisory findings you are responsible for, with their outstanding corrective actions." />
      <div className="flex flex-wrap items-center gap-3" data-testid="findings-register-summary">
        <Badge variant="outline">Open findings: {isLoading || isError ? '-' : openCount}</Badge>
        <Badge variant="outline">Overdue corrective actions: {isLoading || isError ? '-' : overdueCount}</Badge>
        <div className="ml-auto w-[200px]">
          <Select value={show} onValueChange={(v) => setParams((prev) => { const n = new URLSearchParams(prev); n.set('show', v); return n; })}>
            <SelectTrigger aria-label="Show findings"><SelectValue /></SelectTrigger>
            <SelectContent>
              <SelectItem value="open">Open findings</SelectItem>
              <SelectItem value="closed">Closed findings</SelectItem>
              <SelectItem value="all">All findings</SelectItem>
            </SelectContent>
          </Select>
        </div>
      </div>
      <Card>
        <CardContent className="p-0">
          {isError ? (
            <p className="p-6 text-sm text-destructive">The findings could not be loaded. Refresh the page to try again.</p>
          ) : isLoading ? (
            <p className="p-6 text-sm text-muted-foreground">Loading findings...</p>
          ) : rows.length === 0 ? (
            <p className="p-6 text-sm text-muted-foreground">No findings to show.</p>
          ) : (
            <div className="overflow-x-auto">
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Reference</TableHead><TableHead>Institution</TableHead><TableHead>Finding</TableHead>
                    <TableHead>Severity</TableHead><TableHead>Status</TableHead><TableHead>Open actions</TableHead>
                    <TableHead>Overdue</TableHead><TableHead>Escalated</TableHead><TableHead>Issued</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {rows.map((r) => {
                    const c = data?.counts.get(r.id) ?? { open: 0, overdue: 0, escalated: 0 };
                    return (
                      <TableRow key={r.id}>
                        <TableCell className="font-mono text-xs"><Link className="underline" to={`/supervision/findings/${r.id}`}>{r.reference}</Link></TableCell>
                        <TableCell>{data?.names.get(r.entity_id) ?? 'Not available'}</TableCell>
                        <TableCell className="max-w-[320px]">{r.title}</TableCell>
                        <TableCell>{titleCase(r.severity)}</TableCell>
                        <TableCell><Badge variant="outline" className={statusTone(r.status)}>{titleCase(r.status)}</Badge></TableCell>
                        <TableCell>{c.open}</TableCell>
                        <TableCell>{c.overdue}</TableCell>
                        <TableCell>{c.escalated}</TableCell>
                        <TableCell>{r.issued_at ? formatDateOnly(r.issued_at) : '-'}</TableCell>
                      </TableRow>
                    );
                  })}
                </TableBody>
              </Table>
            </div>
          )}
          {data && data.total > data.rows.length ? (
            <p className="border-t p-3 text-xs text-muted-foreground">Showing the newest {data.rows.length} of {data.total} findings.</p>
          ) : null}
        </CardContent>
      </Card>
    </div>
  );
}
