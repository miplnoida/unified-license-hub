/* eslint-disable react-refresh/only-export-components -- helpers are kept beside the screen that owns them; this rule concerns live reload while developing only */
/**
 * Publication of an enforcement outcome is a separate, independently authorised step.
 * The server (`enforcement_publication_action`) decides permission, regulator scope and
 * officer independence; this panel only reflects those rules.
 */
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { formatDateTime } from '@/lib/datetime';

const sb = supabase as any;

export const PUBLICATION_STATE_LABEL: Record<string, string> = {
  not_published: 'Not published',
  requested: 'Awaiting authorisation',
  published: 'Published',
  refused: 'Publication refused',
  withdrawn: 'Publication withdrawn',
};

/** Officers who may never authorise publication of this case (mirrors the server rule). */
export function isPublicationConflicted(
  userId: string | null | undefined,
  row: { publication_requested_by?: string | null; referred_by?: string | null; opened_by?: string | null; decision_authority?: string | null },
): boolean {
  if (!userId) return true;
  return [row.publication_requested_by, row.referred_by, row.opened_by, row.decision_authority].includes(userId);
}

export function EnforcementPublicationPanel({ caseId }: { caseId: string }) {
  const { user } = useAuth();
  const qc = useQueryClient();
  const [summary, setSummary] = useState('');
  const [note, setNote] = useState('');

  const { data: row, isLoading, error } = useQuery({
    queryKey: ['enforcement_publication', caseId],
    queryFn: async () => {
      const { data, error } = await sb.from('enforcement_actions')
        .select('id, decision_at, withdrawn_at, publication_state, public_summary, publication_requested_by, publication_requested_at, publication_decided_by, publication_decided_at, publication_decision_note, referred_by, opened_by, decision_authority')
        .eq('id', caseId).maybeSingle();
      if (error) throw error;
      return data as any;
    },
  });

  const run = useMutation({
    mutationFn: async ({ action, payload }: { action: string; payload: Record<string, unknown> }) => {
      const { data, error } = await sb.rpc('enforcement_publication_action', { _case_id: caseId, _action: action, _payload: payload });
      if (error) throw new Error(error.message);
      return data;
    },
    onSuccess: (_d, v) => {
      toast.success(v.action === 'REQUEST' ? 'Publication requested' : v.action === 'AUTHORISE' ? 'Publication authorised' : v.action === 'REFUSE' ? 'Publication refused' : 'Publication withdrawn');
      setSummary(''); setNote('');
      qc.invalidateQueries({ queryKey: ['enforcement_publication', caseId] });
      qc.invalidateQueries({ queryKey: ['enforcement_case_view', caseId] });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  if (isLoading) return null;
  if (error || !row) {
    return (
      <Card><CardContent className="py-4 text-sm text-destructive">Publication details could not be loaded.</CardContent></Card>
    );
  }

  const state: string = row.publication_state ?? 'not_published';
  const decided = !!row.decision_at && !row.withdrawn_at;
  const canRequest = decided && ['not_published', 'refused', 'withdrawn'].includes(state);
  const conflicted = isPublicationConflicted(user?.id, row);

  return (
    <Card data-testid="enforcement-publication">
      <CardHeader className="pb-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <CardTitle className="text-base">Public outcome</CardTitle>
          <Badge variant={state === 'published' ? 'default' : 'outline'} data-testid="publication-state">
            {PUBLICATION_STATE_LABEL[state] ?? state}
          </Badge>
        </div>
        <CardDescription>
          Nothing about this case is public until a second officer authorises it. Only the institution name, action type,
          outcome, decision date and the summary below are published.
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-4">
        {row.public_summary && (
          <div>
            <div className="text-xs uppercase tracking-wide text-muted-foreground">Public summary</div>
            <p className="mt-1 whitespace-pre-wrap text-sm font-medium" data-testid="publication-summary">{row.public_summary}</p>
            <p className="mt-1 text-xs text-muted-foreground">
              Requested {row.publication_requested_at ? formatDateTime(row.publication_requested_at) : '—'}
              {row.publication_decided_at ? ` · ${PUBLICATION_STATE_LABEL[state] ?? state} ${formatDateTime(row.publication_decided_at)}` : ''}
            </p>
            {row.publication_decision_note && (
              <p className="mt-1 text-sm text-muted-foreground">Note: {row.publication_decision_note}</p>
            )}
          </div>
        )}

        {!decided && <p className="text-sm text-muted-foreground">Publication can be requested once a decision is recorded.</p>}

        {canRequest && (
          <PermissionGate module="enforcement_management" action="workflow_action">
            <div className="space-y-2">
              <Label htmlFor="publication-summary-input">Public summary <span className="text-destructive">*</span></Label>
              <Textarea id="publication-summary-input" rows={3} value={summary} onChange={(e) => setSummary(e.target.value)}
                placeholder="Plain statement of the outcome for the public. Do not include evidence, internal reasoning, complainant details or the institution's representations." />
              <Button size="sm" data-rbac="enforcement_management.workflow_action"
                disabled={summary.trim().length < 20 || run.isPending}
                onClick={() => run.mutate({ action: 'REQUEST', payload: { public_summary: summary.trim() } })}>
                Request publication
              </Button>
            </div>
          </PermissionGate>
        )}

        {state === 'requested' && (
          <PermissionGate module="enforcement_management" action="publish">
            {conflicted ? (
              <p className="text-sm text-muted-foreground" data-testid="publication-independent-note">
                You requested publication, referred this case or took its decision, so another authorised officer must decide on publication.
              </p>
            ) : (
              <div className="space-y-2">
                <Label htmlFor="publication-note-input">Note (required to refuse)</Label>
                <Textarea id="publication-note-input" rows={2} value={note} onChange={(e) => setNote(e.target.value)} />
                <div className="flex flex-wrap gap-2">
                  <Button size="sm" data-rbac="enforcement_management.publish" disabled={run.isPending}
                    onClick={() => run.mutate({ action: 'AUTHORISE', payload: { note: note.trim() } })}>
                    Authorise publication
                  </Button>
                  <Button size="sm" variant="outline" data-rbac="enforcement_management.publish"
                    disabled={note.trim().length < 10 || run.isPending}
                    onClick={() => run.mutate({ action: 'REFUSE', payload: { note: note.trim() } })}>
                    Refuse publication
                  </Button>
                </div>
              </div>
            )}
          </PermissionGate>
        )}

        {state === 'published' && (
          <PermissionGate module="enforcement_management" action="publish">
            <div className="space-y-2">
              <Label htmlFor="publication-withdraw-input">Reason for withdrawing publication</Label>
              <Textarea id="publication-withdraw-input" rows={2} value={note} onChange={(e) => setNote(e.target.value)} />
              <Button size="sm" variant="outline" data-rbac="enforcement_management.publish"
                disabled={note.trim().length < 10 || run.isPending}
                onClick={() => run.mutate({ action: 'WITHDRAW', payload: { note: note.trim() } })}>
                Withdraw publication
              </Button>
            </div>
          </PermissionGate>
        )}
      </CardContent>
    </Card>
  );
}
