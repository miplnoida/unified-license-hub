import { Link } from 'react-router-dom';
import { uploadContentError } from '@/lib/uploadRules';
import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { formatFileSize as formatBytes } from '@/lib/fileSize';
import { FileReviewActions } from '@/components/shared/FileReviewActions';
import { formatDateOnly } from '@/lib/datetime';
import { useCallback, useEffect, useState } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { Card, CardContent } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Textarea } from '@/components/ui/textarea';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from '@/components/ui/collapsible';
import { ChevronDown, ChevronRight, Loader2, MessageSquare, Paperclip, Lock, Download, Eye } from 'lucide-react';
import { supabase } from '@/integrations/supabase/client';
import { applicationRfiClose } from '@/lib/applicationGovernedOps';
import { toast } from 'sonner';
import { formatDistanceToNow } from 'date-fns';
import { useApplicationRfis, type Rfi, type RfiItem } from '@/hooks/useApplicationRfis';
import { RaiseRfiDialog } from './RaiseRfiDialog';
import { validateFile, ACCEPT_STRING, getSignedUrl, secureDownload } from '@/lib/secureFileUpload';
import { dispatchNotificationEvent } from '@/lib/notificationEvents';
import { logAction } from '@/hooks/useAuditLog';
import { rfiAnsweredByResubmission, rfiItemDisplay } from '@/lib/rfiStatusDisplay';


interface ApplicationRfiTabProps {
  applicationId: string;
  currentUserId: string;
  isInternal: boolean;
  isApplicant: boolean;
  /** Set when the owner is looking at a read-only View: where they can answer an open request. */
  respondHref?: string;
  approvalStepActionId?: string | null;
  workflowTypeKey?: string | null;
  sectorId?: string | null;
  formData?: unknown;
}

const statusBadge: Record<string, string> = {
  open: 'bg-orange-100 text-orange-800 border-orange-200',
  responded: 'bg-blue-100 text-blue-800 border-blue-200',
  closed: 'bg-green-100 text-green-800 border-green-200',
  cancelled: 'bg-gray-100 text-gray-700 border-gray-200',
};

export function ApplicationRfiTab({
  applicationId,
  currentUserId,
  isInternal,
  isApplicant,
  respondHref,
  approvalStepActionId,
  workflowTypeKey,
  sectorId,
  formData,
}: ApplicationRfiTabProps) {
  const { rfis, loading, reload: reloadRfis } = useApplicationRfis(applicationId);
  const queryClient = useQueryClient();
  // An information request opening or closing changes the approval conditions too.
  const reload = useCallback(() => {
    void reloadRfis();
    queryClient.invalidateQueries({ queryKey: ['decision_gate_status', applicationId] });
    queryClient.invalidateQueries({ queryKey: ['application-case', applicationId] });
  }, [reloadRfis, queryClient, applicationId]);
  const [closeNotesById, setCloseNotesById] = useState<Record<string, string>>({});
  const [closing, setClosing] = useState<string | null>(null);

  const closeRfi = async (rfi: Rfi) => {
    setClosing(rfi.id);
    try {
      const closeResult = await applicationRfiClose(rfi.id, closeNotesById[rfi.id] || null);

      await supabase
        .from('application_rfi_items' as any)
        .update({ response_status: 'skipped' })
        .eq('rfi_id', rfi.id)
        .neq('response_status', 'responded');

      // Resume SLA on the linked approval step action if it was paused
      if (rfi.approval_step_action_id) {
        await supabase
          .from('approval_step_actions' as any)
          .update({ resumed_at: new Date().toISOString() })
          .eq('id', rfi.approval_step_action_id);
      }

      // If the application was parked in an info-requested state (either by the
      // request_more_info workflow action or an earlier query), clear it back
      // to under_review so applicant dashboards / list "Pending" buckets stop
      // counting it once staff have closed the RFI.
      let statusReverted: { from: string; to: string } | null = null;
      try {
        const { data: appRow } = await supabase
          .from('applications')
          .select('status, applicant_id, application_number')
          .eq('id', applicationId)
          .maybeSingle();
        const revertedFrom = (closeResult as any)?.status_reverted_from ?? null;
        if (revertedFrom) statusReverted = { from: revertedFrom, to: 'under_review' };

        // Notify applicant — in-app row + templated dispatch
        const applicantId = (appRow as any)?.applicant_id ?? null;
        const appNumber = (appRow as any)?.application_number ?? null;
        if (applicantId) {
          await (supabase as any).rpc('workflow_notification_emit', {
            _entity_type: 'application',
            _entity_id: applicationId,
            _title: 'Information request closed',
            _message: `The request for information${appNumber ? ` on ${appNumber}` : ''} has been closed.${closeNotesById[rfi.id] ? ` Notes: ${closeNotesById[rfi.id]}` : ''}`,
            _type: 'rfi',
            _route: `/applications/${applicationId}?tab=rfi`,
          });
        }
        void dispatchNotificationEvent({
          event_key: 'application.rfi_closed',
          entity_type: 'application',
          entity_id: applicationId,
          payload: {
            application_id: applicationId,
            application_number: appNumber,
            applicant_id: applicantId,
            rfi_id: rfi.id,
            closure_notes: closeNotesById[rfi.id] || null,
            deep_link: `/applications/${applicationId}?tab=rfi`,
          },
        });
      } catch {
        // non-fatal
      }

      await logAction('application.rfi_closed', 'application', applicationId, {
        after: {
          rfi_id: rfi.id,
          closure_notes: closeNotesById[rfi.id] || null,
          status_reverted: statusReverted,
        },
      });

      toast.success('RFI closed');
      reload();
    } catch (e: any) {
      toast.error(e.message || 'Failed to close RFI');
    } finally {
      setClosing(null);
    }
  };


  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <div>
          <h3 className="text-lg font-semibold">Requests for Information</h3>
          <p className="text-sm text-muted-foreground">
            Structured information requests raised by reviewers.
          </p>
        </div>
        {isInternal && (
          <RaiseRfiDialog
            applicationId={applicationId}
            raisedBy={currentUserId}
            approvalStepActionId={approvalStepActionId}
            workflowTypeKey={workflowTypeKey}
            sectorId={sectorId}
            formData={formData}
            onCreated={reload}
          />
        )}
      </div>

      {!isApplicant && respondHref && rfis.some((r) => r.status === 'open') && (
        <div className="flex flex-wrap items-center justify-between gap-2 rounded-md border border-amber-400 bg-amber-50 dark:bg-amber-950/30 px-3 py-2 text-sm text-amber-900 dark:text-amber-200">
          <span>This is a read-only view. An information request is waiting for your answer.</span>
          <Button asChild size="sm"><Link to={respondHref}>Answer the request</Link></Button>
        </div>
      )}

      {isApplicant && rfis.some((r) => r.status === 'open') && (
        <div className="rounded-md border border-amber-400 bg-amber-50 dark:bg-amber-950/30 px-3 py-2 text-xs text-amber-900 dark:text-amber-200">
          While a request is open your application is editable — you can correct any form or document from the other tabs,
          then resubmit the application once you have answered the questions below.
        </div>
      )}



      {loading ? (
        <div className="flex items-center justify-center py-8">
          <Loader2 className="h-5 w-5 animate-spin" />
        </div>
      ) : rfis.length === 0 ? (
        <Card>
          <CardContent className="py-8 text-center text-muted-foreground text-sm">
            No information requests raised on this application.
          </CardContent>
        </Card>
      ) : (
        rfis.map((rfi) => (
          <RfiCard
            key={rfi.id}
            rfi={rfi}
            isInternal={isInternal}
            isApplicant={isApplicant}
            currentUserId={currentUserId}
            onChanged={reload}
            closeNote={closeNotesById[rfi.id] || ''}
            setCloseNote={(v) => setCloseNotesById((prev) => ({ ...prev, [rfi.id]: v }))}
            onClose={() => closeRfi(rfi)}
            closingBusy={closing === rfi.id}
          />
        ))
      )}
    </div>
  );
}

interface RfiCardProps {
  rfi: Rfi;
  isInternal: boolean;
  isApplicant: boolean;
  currentUserId: string;
  onChanged: () => void;
  closeNote: string;
  setCloseNote: (v: string) => void;
  onClose: () => void;
  closingBusy: boolean;
}

function RfiCard({
  rfi,
  isInternal,
  isApplicant,
  currentUserId,
  onChanged,
  closeNote,
  setCloseNote,
  onClose,
  closingBusy,
}: RfiCardProps) {
  const [open, setOpen] = useState(true);
  const totalItems = rfi.items?.length ?? 0;
  const respondedItems = rfi.items?.filter((i) => i.response_status === 'responded').length ?? 0;
  const isOpen = rfi.status === 'open' || rfi.status === 'responded';
  const isClosed = rfi.status === 'closed' || rfi.status === 'cancelled';
  const resubmitted = rfiAnsweredByResubmission(rfi.status, rfi.items);

  return (
    <Card>
      <CardContent className="pt-4 space-y-3">
        <Collapsible open={open} onOpenChange={setOpen}>
          <div className="flex items-start justify-between gap-3">
            <div className="flex-1">
              <div className="flex items-center gap-2 flex-wrap">
                <CollapsibleTrigger asChild>
                  <button className="flex items-center gap-1 text-left">
                    {open ? <ChevronDown className="h-4 w-4" /> : <ChevronRight className="h-4 w-4" />}
                    <span className="font-medium">
                      RFI · {formatDistanceToNow(new Date(rfi.raised_at), { addSuffix: true })}
                    </span>
                  </button>
                </CollapsibleTrigger>
                <Badge className={statusBadge[rfi.status] || ''}>{rfi.status}</Badge>
                {rfi.due_at && (
                  <span className="text-xs text-muted-foreground">
                    Due {formatDateOnly(rfi.due_at)}
                  </span>
                )}
                <span className="text-xs text-muted-foreground ml-auto">
                  {isClosed
                    ? `${respondedItems}/${totalItems} responded · closed`
                    : resubmitted
                      ? `${respondedItems}/${totalItems} answered individually · application resubmitted`
                      : `${respondedItems}/${totalItems} responded`}
                </span>
              </div>
              {rfi.summary && <p className="text-sm mt-2">{rfi.summary}</p>}
              {resubmitted && (
                <p className="text-xs text-muted-foreground mt-2">
                  {isInternal
                    ? 'The applicant resubmitted the application in response to this request. Review the updated application, then close this RFI.'
                    : 'Your resubmitted application has been sent to the reviewer. No further action is needed; this request stays listed until the reviewer closes it.'}
                </p>
              )}
            </div>
          </div>

          <CollapsibleContent className="mt-4 space-y-3">
            {rfi.items?.map((item, idx) => (
              <RfiItemRow
                key={item.id}
                item={item}
                idx={idx}
                isApplicant={isApplicant}
                isInternal={isInternal}
                rfiStatus={rfi.status}
                currentUserId={currentUserId}
                applicationId={rfi.application_id}
                rfiId={rfi.id}
                onChanged={onChanged}
              />
            ))}

            {isInternal && isOpen && (
              <div className="border-t pt-3 space-y-2">
                <Label className="text-xs">Closure notes (optional)</Label>
                <Textarea
                  value={closeNote}
                  onChange={(e) => setCloseNote(e.target.value)}
                  placeholder="Note the outcome of this RFI"
                  rows={2}
                />
                <div className="flex justify-end">
                  <Button size="sm" variant="outline" data-rbac="application_management.close" onClick={onClose} disabled={closingBusy}>
                    {closingBusy && <Loader2 className="mr-2 h-3 w-3 animate-spin" />}
                    Close RFI & resume SLA
                  </Button>
                </div>
              </div>
            )}

            {rfi.status === 'closed' && rfi.closure_notes && (
              <div className="border-t pt-3 text-sm">
                <div className="text-xs text-muted-foreground mb-1">Closure notes</div>
                {rfi.closure_notes}
              </div>
            )}
          </CollapsibleContent>
        </Collapsible>
      </CardContent>
    </Card>
  );
}

const ITEM_TONE_CLASS: Record<string, string> = {
  done: 'bg-green-100 text-green-800 border-green-200',
  resubmitted: 'bg-blue-100 text-blue-800 border-blue-200',
  closed: 'bg-muted text-muted-foreground border-border',
  waiting: 'bg-orange-100 text-orange-800 border-orange-200',
};

interface RfiItemRowProps {
  item: RfiItem;
  idx: number;
  isApplicant: boolean;
  isInternal: boolean;
  rfiStatus: string;
  currentUserId: string;
  applicationId: string;
  rfiId: string;
  onChanged: () => void;
}

function RfiItemRow({
  item,
  idx,
  isApplicant,
  isInternal,
  rfiStatus,
  currentUserId,
  applicationId,
  rfiId,
  onChanged,
}: RfiItemRowProps) {
  const [text, setText] = useState('');
  const [file, setFile] = useState<File | null>(null);
  const [saving, setSaving] = useState(false);
  const rfiClosed = rfiStatus === 'closed' || rfiStatus === 'cancelled';
  const itemDisplay = rfiItemDisplay(rfiStatus, item);

  const alreadyAnswered =
    item.response_status === 'responded' || (item.responses?.length ?? 0) > 0;

  const canRespond =
    isApplicant &&
    (rfiStatus === 'open' || rfiStatus === 'responded') &&
    !alreadyAnswered;


  const submit = async () => {
    const needsText = item.question_type === 'text' || item.question_type === 'both';
    const needsDoc = item.question_type === 'document' || item.question_type === 'both';
    if (needsText && !text.trim()) {
      toast.error('Please enter a response');
      return;
    }
    if (needsDoc && !file) {
      toast.error('Please attach a document');
      return;
    }
    if (file) {
      const v = validateFile(file, { field: `rfi-item-${item.id}` });
      if (!v.valid) {
        toast.error(v.error!);
        return;
      }
      if (await uploadContentError(file)) return;
    }
    setSaving(true);
    try {
      const fileUploadIds: string[] = [];
      if (file) {
        const ext = '.' + file.name.split('.').pop()?.toLowerCase();
        const sanitized = file.name.replace(/[^a-zA-Z0-9._-]/g, '_');
        const filePath = `${currentUserId}/rfi/${rfiId}/${Date.now()}-${sanitized}`;
        const { error: upErr } = await supabase.storage
          .from('secure-documents')
          .upload(filePath, file, { cacheControl: '3600', upsert: false });
        if (upErr) throw upErr;
        const { data: rec, error: dbErr } = await supabase
          .from('file_uploads' as any)
          .insert({
            file_name: file.name,
            file_path: filePath,
            file_size: file.size,
            mime_type: file.type,
            file_extension: ext,
            uploaded_by: currentUserId,
            entity_type: 'rfi_response',
            entity_id: item.id,
            bucket_name: 'secure-documents',
            scan_status: 'pending_scan',
            metadata: { rfi_id: rfiId, rfi_item_id: item.id },
          })
          .select('id')
          .single();
        if (dbErr) throw dbErr;
        fileUploadIds.push((rec as any).id);
      }

      const { data: result, error: rpcErr } = await supabase.rpc(
        'application_rfi_submit_response' as any,
        {
          p_rfi_item_id: item.id,
          p_response_text: text.trim() || null,
          p_file_upload_ids: fileUploadIds,
        } as any,
      );
      if (rpcErr) throw rpcErr;

      const allDone = !!(result as any)?.all_items_done;

      await logAction('application.rfi_responded', 'application', applicationId, {
        after: { rfi_id: rfiId, rfi_item_id: item.id, all_items_done: allDone },
      });


      toast.success('Response submitted');
      setText('');
      setFile(null);
      onChanged();
    } catch (e: any) {
      toast.error(e.message || 'Failed to submit response');
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="border rounded-md p-3">
      <div className="flex items-start justify-between gap-3">
        <div className="flex-1">
          <div className="text-sm font-medium flex items-center gap-2 flex-wrap">
            <span>
              {idx + 1}. {item.prompt}
            </span>
            {item.required && (
              <Badge variant="outline" className="text-xs">
                Required
              </Badge>
            )}
            <Badge variant="secondary" className="text-xs">
              {item.question_type}
            </Badge>
            {item.item_due_at && (
              <span className="text-xs text-muted-foreground">
                Due {formatDateOnly(item.item_due_at)}
              </span>
            )}
          </div>
        </div>
        <Badge className={ITEM_TONE_CLASS[itemDisplay.tone]}>{itemDisplay.label}</Badge>
      </div>

      {(item.responses?.length ?? 0) > 0 && (
        <div className="mt-3 space-y-2">
          {item.responses!.map((r) => (
            <div key={r.id} className="bg-muted/50 rounded p-2 text-sm">
              <div className="text-xs text-muted-foreground mb-1 flex items-center gap-2">
                <MessageSquare className="h-3 w-3" />
                {formatDistanceToNow(new Date(r.submitted_at), { addSuffix: true })}
              </div>
              {r.response_text && <div className="whitespace-pre-wrap">{r.response_text}</div>}
              {r.file_upload_ids.length > 0 && (
                <RfiAttachmentList ids={r.file_upload_ids} />
              )}
            </div>
          ))}
        </div>
      )}

      {canRespond && (
        <div className="mt-3 space-y-2 border-t pt-3">
          {(item.question_type === 'text' || item.question_type === 'both') && (
            <Textarea
              value={text}
              onChange={(e) => setText(e.target.value)}
              placeholder="Your response"
              rows={2}
              disabled={saving}
            />
          )}
          {(item.question_type === 'document' || item.question_type === 'both') && (<>
            <Input
              type="file"
              accept={ACCEPT_STRING}
              onChange={(e) => {
                const chosen = e.target.files?.[0] || null;
                // A refused file is cleared from the picker so it cannot be submitted.
                if (chosen && !validateFile(chosen, { field: `rfi-item-${item.id}` }).valid) { e.target.value = ''; setFile(null); return; }
                setFile(chosen);
              }}
              disabled={saving}
            />
            <UploadRuleNote field={`rfi-item-${item.id}`} maxSizeMB={20} />
          </>)}
          <div className="flex justify-end">
            <Button data-rbac="application_management.edit" size="sm" onClick={submit} disabled={saving}>
              {saving && <Loader2 className="mr-2 h-3 w-3 animate-spin" />}
              Submit response
            </Button>
          </div>
        </div>
      )}

      {!canRespond && isApplicant && rfiClosed && item.response_status !== 'responded' && (
        <div className="mt-3 text-xs text-muted-foreground flex items-center gap-1">
          <Lock className="h-3 w-3" /> This RFI is closed to further responses.
        </div>
      )}
    </div>
  );
}

interface AttachmentRow {
  id: string;
  file_name: string;
  file_path: string;
  file_size: number | null;
  mime_type: string | null;
}


function RfiAttachmentList({ ids }: { ids: string[] }) {
  const [rows, setRows] = useState<Record<string, AttachmentRow>>({});
  const [loading, setLoading] = useState(true);
  useEffect(() => {
    let cancelled = false;
    (async () => {
      setLoading(true);
      const { data } = await supabase
        .from('file_uploads' as any)
        .select('id, file_name, file_path, file_size, mime_type')
        .in('id', ids);
      if (cancelled) return;
      const map: Record<string, AttachmentRow> = {};
      ((data as any[]) || []).forEach((r) => { map[r.id] = r; });
      setRows(map);
      setLoading(false);
    })();
    return () => { cancelled = true; };
  }, [ids.join(',')]);

  const loadFile = async (row: AttachmentRow): Promise<string> => {
    const { url, error } = await getSignedUrl(row.file_path, 300);
    if (!url) throw new Error(error || 'Unable to open attachment');
    return url;
  };

  if (loading) {
    return (
      <div className="mt-2 text-xs text-muted-foreground flex items-center gap-1">
        <Loader2 className="h-3 w-3 animate-spin" /> Loading attachments…
      </div>
    );
  }

  return (
    <div className="mt-2 space-y-1">
      {ids.map((id) => {
        const row = rows[id];
        if (!row) {
          return (
            <div key={id} className="text-xs text-muted-foreground flex items-center gap-1">
              <Paperclip className="h-3 w-3" /> Attachment no longer available
            </div>
          );
        }
        return (
          <div key={id} className="flex items-center justify-between gap-2 rounded border bg-background px-2 py-1">
            <div className="flex items-center gap-2 min-w-0">
              <Paperclip className="h-3 w-3 shrink-0" />
              <FileReviewActions
                parts={['name', 'hint']}
                file={{ name: row.file_name, type: row.mime_type, path: row.file_path }}
                load={() => loadFile(row)}
                nameClassName="text-xs font-normal"
              />
              {row.file_size != null && (
                <span className="text-[10px] text-muted-foreground shrink-0">{formatBytes(row.file_size)}</span>
              )}
            </div>
            <FileReviewActions
              parts={['actions']}
              file={{ name: row.file_name, type: row.mime_type, path: row.file_path }}
              load={() => loadFile(row)}
              buttonClassName="h-6 w-6"
              iconClassName="h-3 w-3"
            />
          </div>
        );
      })}
    </div>
  );
}
