/**
 * Information requests an examination team sent to the signed-in user's
 * institution. Reads only the membership-gated `entity_examination_requests`
 * routine; the response goes through `examination_data_request_respond`,
 * which decides whether this user may answer for that institution.
 */
import { useState } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { acceptPickerFiles, uploadAccept } from '@/lib/uploadRules';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Loader2, Send } from 'lucide-react';
import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { uploadVersionedDocument } from '@/lib/documentVersioning';
import { ResponseDocuments } from '@/components/supervision/ResponseDocuments';
import { formatDate } from '@/lib/datetime';
import { describeExaminationRequestRefusal, examinationRequestState, validateExaminationResponse } from '@/lib/examinationRequests';

const sb = supabase as any;

export default function EntityExaminationRequests() {
  const qc = useQueryClient();
  const [openFor, setOpenFor] = useState<string | null>(null);
  const [text, setText] = useState('');
  const [files, setFiles] = useState<File[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  const requests = useQuery({
    queryKey: ['entity-examination-requests'],
    queryFn: async () => {
      const { data, error: e } = await sb.rpc('entity_examination_requests');
      if (e) throw e;
      return (data ?? []) as any[];
    },
  });

  // Reports formally issued to the user's own institution (for management response, or final); the routine returns nothing else.
  const reports = useQuery({
    queryKey: ['entity-examination-reports'],
    queryFn: async () => {
      const { data, error: e } = await sb.rpc('entity_examination_released_reports');
      if (e) throw e;
      return (data ?? []) as any[];
    },
  });

  const start = (id: string) => { setOpenFor(id); setText(''); setFiles([]); setError(null); };

  const submit = async (r: any) => {
    const problem = validateExaminationResponse(text);
    setError(problem);
    if (problem) return;
    setSaving(true);
    try {
      const { data: auth } = await supabase.auth.getUser();
      const userId = auth?.user?.id;
      if (!userId) { setError('Your session has ended. Sign in again to respond.'); return; }
      const ids: string[] = [];
      for (const file of files) {
        const res = await uploadVersionedDocument({
          file, userId, entityType: 'examination_data_request', entityId: r.id,
          documentType: 'examination_response', documentLabel: 'Examination response document', displayName: file.name,
        });
        if (res.success === false) { setError(`${file.name} could not be uploaded: ${res.error}. Nothing was sent.`); return; }
        ids.push(res.data.groupId);
      }
      const { error: e } = await sb.rpc('examination_data_request_respond', { _request_id: r.id, _response: text.trim(), _document_ids: ids });
      if (e) throw e;
      toast.success('Response sent to the regulator');
      setOpenFor(null); setText(''); setFiles([]);
      await qc.invalidateQueries({ queryKey: ['entity-examination-requests'] });
    } catch (e: any) {
      setError(describeExaminationRequestRefusal(e?.message));
    } finally {
      setSaving(false);
    }
  };

  const rows = requests.data ?? [];
  const open = rows.filter((r) => examinationRequestState(r).canRespond);
  const other = rows.filter((r) => !examinationRequestState(r).canRespond);

  const card = (r: any) => {
    const state = examinationRequestState(r);
    return (
      <div key={r.id} className="rounded border p-3 space-y-2" data-testid={`exam-request-${r.reference}`}>
        <div className="flex flex-wrap items-start justify-between gap-2">
          <div>
            <div className="font-mono text-xs text-muted-foreground">{r.reference} · Examination {r.examination_reference}</div>
            <div className="font-medium">{r.title}</div>
          </div>
          <Badge variant={state.overdue ? 'destructive' : 'outline'}>{state.label}</Badge>
        </div>
        {r.description && <p className="text-sm whitespace-pre-wrap">{r.description}</p>}
        <div className="text-xs text-muted-foreground">
          {r.entity_name} · Sent {r.issued_at ? formatDate(r.issued_at) : '—'} · Due {r.due_date ? formatDate(r.due_date) : '—'}
          {r.data_format ? ` · Format: ${r.data_format}` : ''}
        </div>
        {r.outstanding_items && <p className="text-sm"><span className="text-muted-foreground">Still needed: </span>{r.outstanding_items}</p>}
        {r.entity_response && (
          <div className="rounded bg-muted/40 p-2 text-sm">
            <div className="text-xs text-muted-foreground">Your institution's response{r.responded_at ? ` · ${formatDate(r.responded_at)}` : ''}</div>
            <div className="whitespace-pre-wrap">{r.entity_response}</div>
          </div>
        )}
        <ResponseDocuments groupIds={r.response_document_ids} label="Documents sent" />
        {state.canRespond && (openFor === r.id ? (
          <div className="space-y-2">
            <div>
              <Label htmlFor={`exam-response-${r.id}`}>Your response <span className="text-destructive">*</span></Label>
              <Textarea id={`exam-response-${r.id}`} rows={4} value={text} aria-invalid={!!error} onChange={(e) => setText(e.target.value)} />
            </div>
            <div className="space-y-1">
              <Label htmlFor={`exam-files-${r.id}`}>Documents</Label>
              <Input id={`exam-files-${r.id}`} type="file" multiple accept={uploadAccept('any')}
                onChange={(e) => { void acceptPickerFiles(e.currentTarget, 'any', `exam-response-${r.id}`).then(setFiles); }} />
              <UploadRuleNote field={`exam-response-${r.id}`} maxSizeMB={20} />
              {files.length > 0 && <p className="text-xs text-muted-foreground">{files.map((f) => f.name).join(', ')}</p>}
            </div>
            {error && <p role="alert" className="text-sm text-destructive">{error}</p>}
            <div className="flex gap-2">
              <Button size="sm" disabled={saving} onClick={() => void submit(r)}>
                {saving ? <Loader2 className="mr-1 h-4 w-4 animate-spin" /> : <Send className="mr-1 h-4 w-4" />}Send response
              </Button>
              <Button size="sm" variant="ghost" disabled={saving} onClick={() => setOpenFor(null)}>Cancel</Button>
            </div>
          </div>
        ) : (
          <Button size="sm" variant="outline" onClick={() => start(r.id)}>Respond</Button>
        ))}
      </div>
    );
  };

  return (
    <DashboardLayout>
      <PageHeader title="Examination Requests" description="Information your regulator has asked for during an examination. Send your response and documents before the due date." />
      {requests.isLoading ? <Loader2 className="h-5 w-5 animate-spin" />
        : requests.isError ? <p className="text-sm text-destructive">Examination requests could not be loaded.</p> : (
          <>
            <Card>
              <CardHeader><CardTitle>To answer ({open.length})</CardTitle></CardHeader>
              <CardContent className="space-y-3">
                {open.length === 0 && <p className="text-sm text-muted-foreground">No examination request is waiting for your response.</p>}
                {open.map(card)}
              </CardContent>
            </Card>
            <Card className="mt-4">
              <CardHeader><CardTitle>Answered ({other.length})</CardTitle></CardHeader>
              <CardContent className="space-y-3">
                {other.length === 0 && <p className="text-sm text-muted-foreground">Nothing answered yet.</p>}
                {other.map(card)}
              </CardContent>
            </Card>
          </>
        )}
      <Card className="mt-4" data-testid="issued-examination-reports">
        <CardHeader><CardTitle>Issued examination reports ({reports.data?.length ?? 0})</CardTitle></CardHeader>
        <CardContent className="space-y-3">
          {reports.isLoading ? <Loader2 className="h-5 w-5 animate-spin" />
            : reports.isError ? <p className="text-sm text-destructive">Issued examination reports could not be loaded.</p>
            : (reports.data ?? []).length === 0 ? <p className="text-sm text-muted-foreground">No examination report has been issued to your institution.</p>
            : (reports.data ?? []).map((r) => (
              <div key={r.id} className="rounded border p-3 space-y-2" data-testid={`exam-report-${r.examination_reference}`}>
                <div className="font-mono text-xs text-muted-foreground">Examination {r.examination_reference} · {r.entity_name} · Issued {formatDate(r.issued_at)}</div>
                <div className="flex flex-wrap items-center gap-2">
                  <span className="font-medium">{r.title || (r.report_type === 'final' ? 'Final report' : 'Report for management response')}</span>
                  <Badge variant={r.report_type === 'final' ? 'default' : 'secondary'}>{r.report_type === 'final' ? 'Final report' : 'For management response'}</Badge>
                </div>
                {r.report_type !== 'final' && r.response_due_date && <p className="text-xs text-muted-foreground">Response due {formatDate(r.response_due_date)}</p>}
                {r.executive_summary && <p className="text-sm whitespace-pre-wrap">{r.executive_summary}</p>}
                {r.content && <p className="text-sm whitespace-pre-wrap">{r.content}</p>}
              </div>
            ))}
        </CardContent>
      </Card>
    </DashboardLayout>
  );
}
