import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { Link } from 'react-router-dom';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { THREAD_STATE_LABELS } from '@/hooks/useCorrespondence';
import { formatDateTime } from '@/lib/datetime';

interface RequestPage {
  total: number;
  rows: Array<{ id: string; reference: string; subject: string; thread_state: string; due_at: string | null }>;
}

/** Only institution-facing correspondence; personal declarations remain individual-only. */
export function InstitutionFitProperRequests({ entityId }: { entityId: string }) {
  const { user } = useAuth();
  const [page, setPage] = useState(0);
  const size = 25;
  const { data, isLoading, error, refetch } = useQuery({
    queryKey: ['institution-fp-requests', user?.id, entityId, page],
    enabled: !!user?.id,
    refetchOnMount: 'always',
    queryFn: async (): Promise<RequestPage> => {
      const { data, error } = await supabase.rpc('institution_fp_requests', {
        _entity_id: entityId, _offset: page * size, _limit: size,
      });
      if (error) throw error;
      return data as unknown as RequestPage;
    },
  });
  return (
    <Card>
      <CardHeader>
        <CardTitle className="text-base">Fit &amp; Proper requests</CardTitle>
        <p className="text-sm text-muted-foreground">Requests addressed to your institution. Each individual completes their personal declaration privately through their secure invitation.</p>
      </CardHeader>
      <CardContent className="space-y-3">
        {error ? <div role="alert" className="text-sm text-destructive">Requests could not be loaded. <Button variant="link" onClick={() => refetch()}>Retry</Button></div> : (
          <div className="overflow-x-auto">
            <Table>
              <TableHeader><TableRow><TableHead>Reference</TableHead><TableHead>Request</TableHead><TableHead>Response due</TableHead><TableHead>Status</TableHead><TableHead>Action</TableHead></TableRow></TableHeader>
              <TableBody>
                {isLoading ? <TableRow><TableCell colSpan={5}>Loading Fit &amp; Proper requests…</TableCell></TableRow> : data?.rows.map((r) => (
                  <TableRow key={r.id}>
                    <TableCell className="font-mono text-xs">{r.reference}</TableCell><TableCell>{r.subject}</TableCell>
                    <TableCell>{r.due_at ? formatDateTime(r.due_at) : '—'}</TableCell>
                    <TableCell><Badge variant="outline">{THREAD_STATE_LABELS[r.thread_state as keyof typeof THREAD_STATE_LABELS] ?? r.thread_state}</Badge></TableCell>
                    <TableCell><Button asChild size="sm" variant="outline"><Link to={`/entity/correspondence/${r.id}`}>Open request</Link></Button></TableCell>
                  </TableRow>
                ))}
                {!isLoading && data?.rows.length === 0 && <TableRow><TableCell colSpan={5} className="py-8 text-center text-muted-foreground">No institution-facing Fit &amp; Proper requests.</TableCell></TableRow>}
              </TableBody>
            </Table>
          </div>
        )}
        {data && (page > 0 || (page + 1) * size < data.total) && <div className="flex items-center justify-between">
          <Button variant="outline" disabled={page === 0} onClick={() => setPage((p) => p - 1)}>Previous</Button>
          <span className="text-sm">Page {page + 1}</span>
          <Button variant="outline" disabled={(page + 1) * size >= data.total} onClick={() => setPage((p) => p + 1)}>Next</Button>
        </div>}
      </CardContent>
    </Card>
  );
}