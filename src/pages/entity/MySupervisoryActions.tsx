import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { acceptPickerFiles, uploadAccept } from '@/lib/uploadRules';
/**
 * Licensee-facing supervisory action remediation workbench.
 *
 * Submission is performed by `submit_prudential_action_response`, which verifies
 * the caller belongs to the regulated entity server-side.
 */
import { useState } from 'react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Input } from '@/components/ui/input';
import { Loader2, Send } from 'lucide-react';
import { toast } from 'sonner';
import { formatDateTime } from '@/lib/datetime';
import { supabase } from '@/integrations/supabase/client';
import { InstitutionFindingsSection } from '@/components/entity/InstitutionFindingsSection';
import { InstitutionEnforcementPanel } from '@/components/entity/InstitutionEnforcementPanel';
import { uploadVersionedDocument } from '@/lib/documentVersioning';
import {
  useMySupervisoryActions,
  useActionResponses,
  useSubmitActionResponse,
} from '@/hooks/usePrudentialActionLifecycle';

/** What the institution sent for this action and what the regulator answered: the receipt of each response. */
function ActionResponseHistory({ actionId, reference }: { actionId: string; reference: string }) {
  const { data = [], isError } = useActionResponses(actionId);
  if (isError) return <p className="text-xs text-destructive">Your earlier responses could not be loaded. Refresh the page to try again.</p>;
  if (data.length === 0) return null;
  return (
    <div className="space-y-2" data-testid={`action-responses-${reference}`}>
      <div className="text-xs font-medium text-muted-foreground">Responses on {reference} ({data.length})</div>
      {data.map((r) => (
        <div key={r.id} className="rounded border bg-muted/30 p-2 text-sm">
          <div className="flex items-center justify-between gap-2">
            <Badge variant={r.kind === 'supervisor_review' ? 'default' : 'secondary'}>
              {r.kind === 'supervisor_review'
                ? `Regulator review - ${r.decision === 'accepted' ? 'Accepted' : 'Returned'}`
                : 'Your response - received'}
            </Badge>
            <span className="text-xs text-muted-foreground">{formatDateTime(r.submitted_at)}</span>
          </div>
          {r.narrative && <div className="mt-1 whitespace-pre-wrap">{r.narrative}</div>}
          {r.evidence_document_ids?.length > 0 && (
            <div className="mt-1 text-xs text-muted-foreground">{r.evidence_document_ids.length} supporting document(s) attached</div>
          )}
        </div>
      ))}
    </div>
  );
}

export default function MySupervisoryActions() {
  const { data = [], isLoading } = useMySupervisoryActions();
  const submit = useSubmitActionResponse();
  const [openFor, setOpenFor] = useState<string | null>(null);
  const [narrative, setNarrative] = useState('');
  const [evidenceFiles, setEvidenceFiles] = useState<File[]>([]);
  const [uploading, setUploading] = useState(false);

  /** Stores each chosen file as a document of this action and returns the document ids. */
  const uploadEvidence = async (actionId: string): Promise<string[] | null> => {
    if (evidenceFiles.length === 0) return [];
    const { data: auth } = await supabase.auth.getUser();
    const userId = auth?.user?.id;
    if (!userId) { toast.error('Your session has ended. Sign in again to upload evidence.'); return null; }
    const ids: string[] = [];
    for (const file of evidenceFiles) {
      const res = await uploadVersionedDocument({
        file, userId,
        entityType: 'prudential_action', entityId: actionId,
        documentType: 'remediation_evidence', documentLabel: 'Remediation evidence',
        displayName: file.name,
      });
      if (res.success === false) {
        toast.error(`${file.name} could not be uploaded: ${res.error}. Nothing was submitted.`);
        return null;
      }
      ids.push(res.data.groupId);
    }
    return ids;
  };

  const submitResponse = async (a: any) => {
    if (a.evidence_required && evidenceFiles.length === 0) {
      toast.error('This action requires supporting evidence. Attach at least one file.');
      return;
    }
    setUploading(true);
    try {
      const documentIds = await uploadEvidence(a.id);
      if (documentIds === null) return;
      await submit.mutateAsync({ action_id: a.id, narrative, document_ids: documentIds });
      setOpenFor(null); setNarrative(''); setEvidenceFiles([]);
    } catch {
      // The mutation reports its own error; the typed response and files stay for a retry.
    } finally {
      setUploading(false);
    }
  };

  const outstanding = data.filter((a: any) => !['completed', 'waived', 'cancelled'].includes(a.status));
  const closed = data.filter((a: any) => ['completed', 'waived', 'cancelled'].includes(a.status));

  return (
    <DashboardLayout>
      <PageHeader
        title="Supervisory Actions"
        description="Remediation actions issued by your regulator. Submit your response and evidence before the due date."
      />

      {isLoading && <Loader2 className="h-5 w-5 animate-spin" />}

      <Card>
        <CardHeader><CardTitle>Outstanding ({outstanding.length})</CardTitle></CardHeader>
        <CardContent className="space-y-3">
          {outstanding.length === 0 && <p className="text-sm text-muted-foreground">No outstanding supervisory actions.</p>}
          {outstanding.map((a: any) => (
            <div key={a.id} className="rounded border p-3 space-y-2">
              <div className="flex items-center justify-between">
                <div>
                  <div className="font-mono text-xs text-muted-foreground">{a.action_reference}</div>
                  <div className="font-medium">{a.title}</div>
                </div>
                <div className="flex items-center gap-2">
                  <Badge variant="outline">{a.status}</Badge>
                  <Badge>{a.severity}</Badge>
                </div>
              </div>
              {a.description && <p className="text-sm whitespace-pre-wrap">{a.description}</p>}
              <div className="text-xs text-muted-foreground">
                Due {a.due_date ?? '—'} · Evidence {a.evidence_required ? 'required' : 'not required'} · Review {a.review_status}
              </div>

              <ActionResponseHistory actionId={a.id} reference={a.action_reference} />

              {openFor === a.id ? (
                <div className="space-y-2">
                  <Label>Your response <span className="text-destructive">*</span></Label>
                  <Textarea rows={4} value={narrative} onChange={(e) => setNarrative(e.target.value)} />
                  <div className="space-y-1">
                    <Label htmlFor={`evidence-${a.id}`}>
                      Supporting evidence {a.evidence_required && <span className="text-destructive">*</span>}
                    </Label>
                    <Input
                      id={`evidence-${a.id}`} type="file" multiple accept={uploadAccept('any')}
                      onChange={(e) => { void acceptPickerFiles(e.currentTarget, 'any', `supervisory-evidence-${a.id}`).then(setEvidenceFiles); }}
                    />
                    <UploadRuleNote field={`supervisory-evidence-${a.id}`} maxSizeMB={20} />
                    {evidenceFiles.length > 0 && (
                      <p className="text-xs text-muted-foreground">{evidenceFiles.map(f => f.name).join(', ')}</p>
                    )}
                  </div>
                  <div className="flex gap-2">
                    <Button data-rbac="licensee_management.edit"
                      size="sm"
                      disabled={narrative.trim().length < 5 || submit.isPending || uploading || (a.evidence_required && evidenceFiles.length === 0)}
                      onClick={() => void submitResponse(a)}
                    >
                      {submit.isPending || uploading ? <Loader2 className="h-4 w-4 mr-1 animate-spin" /> : <Send className="h-4 w-4 mr-1" />}
                      Submit response
                    </Button>
                    <Button size="sm" variant="ghost" onClick={() => setOpenFor(null)}>Cancel</Button>
                  </div>
                </div>
              ) : (
                <Button data-rbac="licensee_management.edit" size="sm" variant="outline" onClick={() => { setOpenFor(a.id); setNarrative(''); setEvidenceFiles([]); }}>
                  Respond
                </Button>
              )}
            </div>
          ))}
        </CardContent>
      </Card>

      <Card className="mt-4">
        <CardHeader><CardTitle>Closed ({closed.length})</CardTitle></CardHeader>
        <CardContent className="space-y-2">
          {closed.length === 0 && <p className="text-sm text-muted-foreground">Nothing closed yet.</p>}
          {closed.map((a: any) => (
            <div key={a.id} className="space-y-2 border-b pb-2 text-sm">
              <div className="flex items-center justify-between">
                <span><span className="font-mono text-xs text-muted-foreground mr-2">{a.action_reference}</span>{a.title}</span>
                <Badge variant="outline">{a.status}</Badge>
              </div>
              {/* A closed action keeps the institution's own responses and the regulator's review on record. */}
              <ActionResponseHistory actionId={a.id} reference={a.action_reference} />
            </div>
          ))}
        </CardContent>
      </Card>

      <InstitutionFindingsSection />
      <InstitutionEnforcementPanel />
    </DashboardLayout>
  );
}
