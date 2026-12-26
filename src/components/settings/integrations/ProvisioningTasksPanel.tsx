/**
 * Licence set-up jobs (portal access and licence certificate after an approval).
 * Operators see every job and can run a failed one again with a reason; the
 * server command re-checks the right, records the reason and resets the job
 * so the normal worker picks it up. Completed jobs cannot be run again.
 */
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { useToast } from '@/hooks/use-toast';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { integrationOperatorMessage } from '@/lib/integrationOperatorMessages';
import { formatDateTime } from '@/lib/datetime';
import { AlertCircle, Loader2, RotateCcw } from 'lucide-react';

type Task = {
  id: string;
  application_number: string | null;
  task_key: string;
  status: string;
  attempts: number;
  max_attempts: number;
  last_error: string | null;
  last_attempt_at: string | null;
  succeeded_at: string | null;
  created_at: string;
  replay_count: number;
  replayed_at: string | null;
  replay_note: string | null;
};

const TASK_LABEL: Record<string, string> = {
  portal_access: 'Portal access',
  license_certificate: 'Licence certificate',
};
const STATUS_LABEL: Record<string, string> = {
  pending: 'Waiting',
  processing: 'Running',
  succeeded: 'Completed',
  failed: 'Failed – will retry',
  dead_letter: 'Failed – stopped',
};
const STATUS_TONE: Record<string, string> = {
  pending: 'bg-primary/10 text-primary',
  processing: 'bg-primary/10 text-primary',
  succeeded: 'bg-secondary/15 text-secondary',
  failed: 'bg-destructive/10 text-destructive',
  dead_letter: 'bg-destructive/10 text-destructive',
};

export function ProvisioningTasksPanel() {
  const { toast } = useToast();
  const qc = useQueryClient();
  const { hasPermission } = useUserDynamicPermissions();
  const canOperate = hasPermission('settings', 'edit') || hasPermission('integration_management', 'manage');
  const [status, setStatus] = useState('open');
  const [target, setTarget] = useState<Task | null>(null);
  const [reason, setReason] = useState('');

  const tasks = useQuery({
    queryKey: ['licensing-provisioning-tasks'],
    refetchInterval: 30_000,
    queryFn: async () => {
      const { data, error } = await (supabase.rpc as any)('licensing_provisioning_task_list', { _status: null });
      if (error) throw error;
      return (data ?? []) as Task[];
    },
  });

  const replay = useMutation({
    mutationFn: async (vars: { id: string; note: string }) => {
      const { error } = await (supabase.rpc as any)('licensing_provisioning_replay', {
        _id: vars.id, _justification: vars.note,
      });
      if (error) throw error;
      // Ask the worker to pick it up now; the minute schedule covers a failed request.
      await (supabase.rpc as any)('integration_operator_run_worker', { _worker: 'licensing-provisioning-worker' });
    },
    onSuccess: () => {
      toast({ title: 'Job queued to run again', description: 'The reason was recorded. The result appears here within a minute.' });
      setTarget(null);
      setReason('');
      qc.invalidateQueries({ queryKey: ['licensing-provisioning-tasks'] });
    },
    onError: (e: unknown) => {
      toast({ title: 'Job was not queued', description: integrationOperatorMessage(e), variant: 'destructive' });
      qc.invalidateQueries({ queryKey: ['licensing-provisioning-tasks'] });
    },
  });

  const rows = (tasks.data ?? []).filter((t) =>
    status === 'all' ? true : status === 'open' ? t.status !== 'succeeded' : t.status === status,
  );
  const stopped = (tasks.data ?? []).filter((t) => t.status === 'dead_letter').length;

  return (
    <Card>
      <CardHeader className="flex-row items-start justify-between gap-4 space-y-0">
        <div>
          <CardTitle className="text-base">Licence set-up jobs</CardTitle>
          <CardDescription>
            Portal access and licence certificate work started by an approval. {stopped} stopped after repeated failures.
          </CardDescription>
        </div>
        <div className="w-48">
          <Select value={status} onValueChange={setStatus}>
            <SelectTrigger aria-label="Job status"><SelectValue /></SelectTrigger>
            <SelectContent>
              <SelectItem value="open">Not completed</SelectItem>
              <SelectItem value="dead_letter">Failed – stopped</SelectItem>
              <SelectItem value="failed">Failed – will retry</SelectItem>
              <SelectItem value="pending">Waiting</SelectItem>
              <SelectItem value="succeeded">Completed</SelectItem>
              <SelectItem value="all">All jobs</SelectItem>
            </SelectContent>
          </Select>
        </div>
      </CardHeader>
      <CardContent>
        {tasks.isLoading ? (
          <div className="py-10 flex justify-center"><Loader2 className="h-5 w-5 animate-spin text-muted-foreground" /></div>
        ) : tasks.error ? (
          <p className="flex items-center gap-2 py-6 text-sm text-destructive" role="alert">
            <AlertCircle className="h-4 w-4" /> {integrationOperatorMessage(tasks.error)}
          </p>
        ) : rows.length === 0 ? (
          <p className="py-8 text-center text-sm text-muted-foreground">No licence set-up jobs match this filter.</p>
        ) : (
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Application</TableHead>
                  <TableHead>Job</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead>Attempts</TableHead>
                  <TableHead>Last attempt</TableHead>
                  <TableHead>Last failure</TableHead>
                  <TableHead>Run again</TableHead>
                  <TableHead className="text-right">Action</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {rows.map((t) => (
                  <TableRow key={t.id}>
                    <TableCell className="font-mono text-xs whitespace-nowrap">{t.application_number ?? '—'}</TableCell>
                    <TableCell className="whitespace-nowrap text-sm">{TASK_LABEL[t.task_key] ?? t.task_key}</TableCell>
                    <TableCell>
                      <Badge variant="secondary" className={STATUS_TONE[t.status] ?? ''}>{STATUS_LABEL[t.status] ?? t.status}</Badge>
                    </TableCell>
                    <TableCell className="font-mono text-sm">{t.attempts}/{t.max_attempts}</TableCell>
                    <TableCell className="whitespace-nowrap text-xs">{t.last_attempt_at ? formatDateTime(t.last_attempt_at) : '—'}</TableCell>
                    <TableCell className="max-w-[260px] text-xs text-muted-foreground">
                      {t.status === 'succeeded' ? '—' : t.last_error ? 'The set-up step did not complete.' : '—'}
                    </TableCell>
                    <TableCell className="text-xs">
                      {t.replay_count > 0 ? `${t.replay_count}× – ${t.replay_note ?? ''}` : '—'}
                    </TableCell>
                    <TableCell className="text-right">
                      {canOperate && (t.status === 'dead_letter' || t.status === 'failed') && (
                        <Button variant="outline" size="sm" data-rbac="integration_management.manage" onClick={() => setTarget(t)}>
                          <RotateCcw className="h-4 w-4 mr-2" />Run again
                        </Button>
                      )}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
        )}
      </CardContent>

      <Dialog open={!!target} onOpenChange={(o) => { if (!o) { setTarget(null); setReason(''); } }}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Run this job again</DialogTitle>
            <DialogDescription>
              {target ? `${TASK_LABEL[target.task_key] ?? target.task_key} for ${target.application_number ?? 'the application'}. ` : ''}
              The job starts from its first attempt. Your reason is recorded in the audit log.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-2">
            <Label htmlFor="provisioning-replay-reason">Reason <span className="text-destructive">*</span></Label>
            <Textarea id="provisioning-replay-reason" rows={3} value={reason} onChange={(e) => setReason(e.target.value)} />
            {reason.trim().length > 0 && reason.trim().length < 5 && (
              <p className="text-xs text-destructive">Enter a reason of at least 5 characters.</p>
            )}
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => { setTarget(null); setReason(''); }}>Cancel</Button>
            <Button
              data-rbac="settings.edit"
              disabled={!canOperate || reason.trim().length < 5 || replay.isPending}
              onClick={() => target && replay.mutate({ id: target.id, note: reason.trim() })}
            >
              {replay.isPending && <Loader2 className="h-4 w-4 mr-2 animate-spin" />}
              Run again
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </Card>
  );
}
