import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import Swal from 'sweetalert2';
import { supabase } from '@/integrations/supabase/client';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { useToast } from '@/hooks/use-toast';
import { useAuth } from '@/contexts/AuthContext';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { destinationDecisionMessage } from '@/lib/integrationDestination';
import { ShieldAlert } from 'lucide-react';

type PendingRow = {
  id: string;
  name: string;
  base_url: string | null;
  approved_host: string | null;
  pending_base_url: string | null;
  pending_base_url_by: string | null;
  pending_base_url_at: string | null;
};

export const PENDING_DESTINATIONS_KEY = ['integration-pending-destinations'] as const;

/** Address changes held until a second person approves them. Renders nothing when none are waiting. */
export function PendingDestinationsPanel() {
  const { toast } = useToast();
  const { user } = useAuth();
  const { isSuperAdmin } = useUserDynamicPermissions();
  const qc = useQueryClient();

  const { data: rows = [], error } = useQuery({
    queryKey: PENDING_DESTINATIONS_KEY,
    queryFn: async () => {
      const { data, error: readError } = await supabase
        .from('integration_connections')
        .select('id, name, base_url, approved_host, pending_base_url, pending_base_url_by, pending_base_url_at')
        .not('pending_base_url', 'is', null)
        .order('pending_base_url_at', { ascending: true });
      if (readError) throw readError;
      return (data ?? []) as PendingRow[];
    },
  });

  const decide = useMutation({
    mutationFn: async (input: { id: string; approve: boolean }) => {
      const { error: rpcError } = await supabase.rpc('integration_destination_decide', {
        _connection_id: input.id, _approve: input.approve,
      });
      if (rpcError) throw rpcError;
      return input.approve;
    },
    onSuccess: (approved) => {
      toast({ title: approved ? 'Address approved' : 'Address change rejected' });
      qc.invalidateQueries({ queryKey: PENDING_DESTINATIONS_KEY });
      qc.invalidateQueries({ queryKey: ['integration-health'] });
    },
    onError: (e: unknown) => toast({
      title: 'Decision not saved', description: destinationDecisionMessage(e), variant: 'destructive',
    }),
  });

  const confirmApprove = async (row: PendingRow) => {
    const result = await Swal.fire({
      title: 'Approve this address?',
      text: `${row.name} will start sending to ${row.pending_base_url}.`,
      icon: 'warning',
      showCancelButton: true,
      confirmButtonText: 'Approve address',
    });
    if (result.isConfirmed) decide.mutate({ id: row.id, approve: true });
  };

  if (error) {
    return (
      <Card className="border-destructive/40">
        <CardContent className="py-4 text-sm text-destructive">
          Address changes awaiting approval could not be loaded.
        </CardContent>
      </Card>
    );
  }
  if (rows.length === 0) return null;

  return (
    <Card className="border-amber-300 bg-amber-50/50">
      <CardHeader className="pb-2">
        <CardTitle className="text-base flex items-center gap-2">
          <ShieldAlert className="h-4 w-4 text-amber-700" />
          Address changes awaiting approval ({rows.length})
        </CardTitle>
      </CardHeader>
      <CardContent className="space-y-3">
        <p className="text-sm text-muted-foreground">
          A new address is not used until a Super Administrator other than the person who proposed it approves it.
          Until then the connection keeps sending to its current address.
        </p>
        {rows.map((row) => {
          const own = row.pending_base_url_by === user?.id;
          return (
            <div key={row.id} className="flex flex-wrap items-center justify-between gap-3 rounded-md border bg-background p-3">
              <div className="min-w-0 space-y-1">
                <p className="font-medium">{row.name}</p>
                <p className="text-xs text-muted-foreground">
                  Current: <span className="font-mono">{row.base_url ?? 'none'}</span>
                </p>
                <p className="text-xs">
                  Proposed: <span className="font-mono break-all">{row.pending_base_url}</span>
                </p>
                {own && <p className="text-xs text-muted-foreground">Proposed by you — another Super Administrator must approve.</p>}
              </div>
              <div className="flex gap-2">
                {(isSuperAdmin || own) && (
                  <Button variant="outline" size="sm" disabled={decide.isPending}
                    onClick={() => decide.mutate({ id: row.id, approve: false })}>
                    {own ? 'Withdraw' : 'Reject'}
                  </Button>
                )}
                {isSuperAdmin && !own && (
                  <Button size="sm" disabled={decide.isPending} onClick={() => confirmApprove(row)}>
                    Approve
                  </Button>
                )}
              </div>
            </div>
          );
        })}
      </CardContent>
    </Card>
  );
}
