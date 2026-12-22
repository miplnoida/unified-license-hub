/**
 * Institution-facing findings and corrective actions.
 *
 * Reads only `entity_supervisory_findings` (issued, non-confidential findings of the
 * caller's own institution). Responses go through `supervisory_remediation_transition`,
 * which verifies on the server that the caller belongs to the institution.
 */
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Input } from '@/components/ui/input';
import { Loader2, Send } from 'lucide-react';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { uploadVersionedDocument } from '@/lib/documentVersioning';
import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { acceptPickerFiles, uploadAccept } from '@/lib/uploadRules';
import { formatDateOnly, formatDateTime } from '@/lib/datetime';
import { institutionFindingError, institutionNextStep, INSTITUTION_ACTION_STATUS } from '@/lib/institutionFindings';

const sb = supabase as any;

interface HistoryRow {
  at: string; from_status: string | null; to_status: string | null; by_institution: boolean;
  response: string | null; evidence: { display_name?: string | null }[] | null; regulator_note: string | null;
}
interface ActionRow {
  id: string; reference: string; description: string | null; required_outcome: string | null;
  target_date: string | null; status: string; history: HistoryRow[];
}
interface FindingRow {
  id: string; reference: string; title: string; observation: string | null; required_action: string | null;
  severity: string; status: string; issued_at: string | null; due_date: string | null; entity_name: string; actions: ActionRow[];
}

function ActionHistory({ action }: { action: ActionRow }) {
  const rows = action.history.filter((h) => h.by_institution || h.regulator_note);
  if (rows.length === 0) return null;
  return (
    <div className="space-y-2" data-testid={`finding-action-history-${action.reference}`}>
      <div className="text-xs font-medium text-muted-foreground">History of {action.reference} ({rows.length})</div>
      {rows.map((h, i) => (
        <div key={i} className="rounded border bg-muted/30 p-2 text-sm">
          <div className="flex items-center justify-between gap-2">
            <Badge variant={h.by_institution ? 'secondary' : 'default'}>
              {h.by_institution
                ? (h.to_status === 'EVIDENCE_SUBMITTED' ? 'Your evidence - received' : 'Your action plan - received')
                : (h.to_status === 'OPEN' ? 'Regulator - returned for correction' : 'Regulator - action plan accepted')}
            </Badge>
            <span className="text-xs text-muted-foreground">{formatDateTime(h.at)}</span>
          </div>
          <div className="mt-1 whitespace-pre-wrap">{h.by_institution ? h.response : h.regulator_note}</div>
          {h.by_institution && (h.evidence?.length ?? 0) > 0 && (
            <div className="mt-1 text-xs text-muted-foreground">
              Documents: {h.evidence!.map((d) => d.display_name || 'document').join(', ')}
            </div>
          )}
        </div>
      ))}
    </div>
  );
}

export function InstitutionFindingsSection() {
  const qc = useQueryClient();
  const { data = [], isLoading, isError } = useQuery({
    queryKey: ['entity_supervisory_findings'],
    queryFn: async () => {
      const { data, error } = await sb.rpc('entity_supervisory_findings');
      if (error) throw error;
      return (data ?? []) as FindingRow[];
    },
  });
  const [openFor, setOpenFor] = useState<string | null>(null);
  const [text, setText] = useState('');
  const [files, setFiles] = useState<File[]>([]);

  const submit = useMutation({
    mutationFn: async ({ action, toStatus }: { action: ActionRow; toStatus: string }) => {
      const { data: auth } = await supabase.auth.getUser();
      const userId = auth?.user?.id;
      if (!userId) throw new Error('Your session has ended. Sign in again to respond.');
      const evidence: { document_id: string; document_reference: null; display_name: string }[] = [];
      for (const file of files) {
        const res = await uploadVersionedDocument({
          file, userId, entityType: 'supervisory_remediation_action', entityId: action.id,
          documentType: 'remediation_evidence', documentLabel: 'Corrective action evidence', displayName: file.name,
        });
        if (res.success === false) throw new Error(`${file.name} could not be uploaded: ${res.error}. Nothing was submitted.`);
        evidence.push({ document_id: res.data.groupId, document_reference: null, display_name: file.name });
      }
      const { error } = await sb.rpc('supervisory_remediation_transition', {
        _action_id: action.id, _to_status: toStatus, _rationale: null,
        _entity_response: text.trim(), _evidence: evidence.length > 0 ? evidence : null,
      });
      if (error) throw new Error(institutionFindingError(error.message));
    },
    onSuccess: () => {
      toast.success('Your response was sent to the regulator.');
      setOpenFor(null); setText(''); setFiles([]);
      void qc.invalidateQueries({ queryKey: ['entity_supervisory_findings'] });
    },
    onError: (e: Error) => toast.error(e.message),
  });

  return (
    <Card className="mt-4" data-testid="institution-findings">
      <CardHeader><CardTitle>Findings and corrective actions ({data.length})</CardTitle></CardHeader>
      <CardContent className="space-y-4">
        {isLoading && <Loader2 className="h-5 w-5 animate-spin" />}
        {isError && <p className="text-sm text-destructive">Your findings could not be loaded. Refresh the page to try again.</p>}
        {!isLoading && !isError && data.length === 0 && (
          <p className="text-sm text-muted-foreground">No findings have been issued to your institution.</p>
        )}
        {data.map((f) => (
          <div key={f.id} className="space-y-3 rounded border p-3" data-testid={`institution-finding-${f.reference}`}>
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div>
                <div className="font-mono text-xs text-muted-foreground">{f.reference}</div>
                <div className="font-medium">{f.title}</div>
              </div>
              <div className="flex items-center gap-2">
                <Badge variant="outline">{f.status === 'CLOSED' ? 'Closed' : 'Open'}</Badge>
                <Badge>{f.severity}</Badge>
              </div>
            </div>
            {f.observation && <p className="whitespace-pre-wrap text-sm">{f.observation}</p>}
            {f.required_action && <p className="text-sm"><span className="text-muted-foreground">Required action: </span>{f.required_action}</p>}
            <div className="text-xs text-muted-foreground">Issued {f.issued_at ? formatDateOnly(f.issued_at) : '-'}</div>

            {f.actions.length === 0 && <p className="text-sm text-muted-foreground">No corrective action has been requested yet.</p>}
            {f.actions.map((a) => {
              const next = institutionNextStep(a.status);
              const needsEvidence = next?.toStatus === 'EVIDENCE_SUBMITTED';
              return (
                <div key={a.id} className="space-y-2 rounded border bg-background p-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <span className="font-mono text-xs">{a.reference}</span>
                    <Badge variant="outline">{INSTITUTION_ACTION_STATUS[a.status] ?? a.status}</Badge>
                  </div>
                  <p className="text-sm">{a.description}</p>
                  {a.required_outcome && <p className="text-xs text-muted-foreground">Required outcome: {a.required_outcome}</p>}
                  <div className="text-xs text-muted-foreground">Due {a.target_date ? formatDateOnly(a.target_date) : '-'}</div>
                  <ActionHistory action={a} />
                  {next && openFor === a.id ? (
                    <div className="space-y-2">
                      <Label htmlFor={`finding-response-${a.id}`}>{next.fieldLabel} <span className="text-destructive">*</span></Label>
                      <Textarea id={`finding-response-${a.id}`} rows={4} value={text} onChange={(e) => setText(e.target.value)} />
                      <div className="space-y-1">
                        <Label htmlFor={`finding-evidence-${a.id}`}>
                          Supporting documents {needsEvidence && <span className="text-destructive">*</span>}
                        </Label>
                        <Input
                          id={`finding-evidence-${a.id}`} type="file" multiple accept={uploadAccept('any')}
                          onChange={(e) => { void acceptPickerFiles(e.currentTarget, 'any', `finding-evidence-${a.id}`).then(setFiles); }}
                        />
                        <UploadRuleNote field={`finding-evidence-${a.id}`} maxSizeMB={20} />
                        {files.length > 0 && <p className="text-xs text-muted-foreground">{files.map((x) => x.name).join(', ')}</p>}
                      </div>
                      <div className="flex gap-2">
                        <Button
                          size="sm"
                          disabled={text.trim().length < 10 || submit.isPending || (needsEvidence && files.length === 0)}
                          onClick={() => submit.mutate({ action: a, toStatus: next.toStatus })}
                        >
                          {submit.isPending ? <Loader2 className="mr-1 h-4 w-4 animate-spin" /> : <Send className="mr-1 h-4 w-4" />}
                          {next.buttonLabel}
                        </Button>
                        <Button size="sm" variant="ghost" onClick={() => setOpenFor(null)}>Cancel</Button>
                      </div>
                    </div>
                  ) : next ? (
                    <Button size="sm" variant="outline" onClick={() => { setOpenFor(a.id); setText(''); setFiles([]); }}>
                      {next.openLabel} {a.reference}
                    </Button>
                  ) : null}
                </div>
              );
            })}
          </div>
        ))}
      </CardContent>
    </Card>
  );
}
