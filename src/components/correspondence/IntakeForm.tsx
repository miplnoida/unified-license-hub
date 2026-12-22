import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { acceptPickerFiles, uploadAccept } from '@/lib/uploadRules';
import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle, DialogTrigger } from '@/components/ui/dialog';
import { Inbox, Loader2, Paperclip, X } from 'lucide-react';
import { toast } from 'sonner';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { CATEGORIES } from '@/pages/correspondence/seed';
import {
  useCreateCorrespondenceThread,
  uploadCorrespondenceFile,
  THREAD_TYPE_LABELS,
  type ThreadType,
} from '@/hooks/useCorrespondence';


export interface IntakeCaseContext {
  sourceType: string;
  sourceId: string;
  sourceReference?: string | null;
  licenseeId?: string | null;
}

export function IntakeForm({
  caseContext,
  triggerLabel,
  triggerVariant,
  onCreated,
  capturedInbound = true,
}: {
  caseContext?: IntakeCaseContext;
  triggerLabel?: string;
  triggerVariant?: 'default' | 'outline' | 'secondary';
  onCreated?: (threadId: string) => void;
  capturedInbound?: boolean;
} = {}) {
  const [open, setOpen] = useState(false);
  const navigate = useNavigate();
  const create = useCreateCorrespondenceThread();

  const [channel, setChannel] = useState('email');
  const [category, setCategory] = useState('General');
  const [priority, setPriority] = useState('normal');
  const [senderName, setSenderName] = useState('');
  const [senderOrg, setSenderOrg] = useState('');
  const [senderEmail, setSenderEmail] = useState('');
  const [subject, setSubject] = useState('');
  const [summary, setSummary] = useState('');
  const [body, setBody] = useState('');
  const [tags, setTags] = useState('');
  const [threadType, setThreadType] = useState<ThreadType>('general_correspondence');
  const [sourceType, setSourceType] = useState(caseContext?.sourceType ?? 'none');
  const [sourceReference, setSourceReference] = useState(caseContext?.sourceReference ?? '');
  const [licenseeId, setLicenseeId] = useState(caseContext?.licenseeId ?? 'none');
  const [licenseeQuery, setLicenseeQuery] = useState('');
  const [files, setFiles] = useState<File[]>([]);
  const [saving, setSaving] = useState(false);

  // A reference is only meaningful with a case type: "Not linked" never carries one.
  const caseTypeChosen = sourceType !== 'none';
  const normalizedSourceReference = caseTypeChosen ? sourceReference.trim() : '';
  const changeSourceType = (value: string) => {
    setSourceType(value);
    if (value === 'none') setSourceReference('');
  };
  const applicationLinkRequested = sourceType === 'application'
    && (!!caseContext?.sourceId || normalizedSourceReference.length > 0);

  const {
    data: applicationMatch,
    isLoading: applicationLoading,
    isError: applicationLookupError,
    refetch: retryApplicationLookup,
  } = useQuery({
    queryKey: ['correspondence-application-link', caseContext?.sourceId ?? null, normalizedSourceReference.toUpperCase()],
    enabled: open && applicationLinkRequested,
    retry: false,
    queryFn: async () => {
      const { data, error } = await (supabase as any)
        .from('applications')
        .select('id, application_number, entity_id, institution:licensees!applications_entity_id_fkey(name)')
        .eq(caseContext?.sourceId ? 'id' : 'application_number', caseContext?.sourceId ?? normalizedSourceReference.toUpperCase())
        .maybeSingle();
      if (error) throw error;
      if (!data) return null;
      return {
        id: data.id as string,
        application_number: data.application_number as string,
        entity_id: data.entity_id as string | null,
        entity_name: (Array.isArray(data.institution) ? data.institution[0]?.name : data.institution?.name) as string | undefined,
      };
    },
  });

  const { data: licensees = [] } = useQuery({
    queryKey: ['correspondence-licensee-search', licenseeQuery],
    enabled: open,
    queryFn: async () => {
      const { data, error } = await (supabase as any).rpc('search_licensees', {
        _q: licenseeQuery || '', _limit: 20, _offset: 0,
      });
      if (error) return [];
      return (data ?? []) as any[];
    },
  });

  const reset = () => {
    setChannel('email'); setCategory('General'); setPriority('normal');
    setSenderName(''); setSenderOrg(''); setSenderEmail(''); setSubject('');
    setSummary(''); setBody(''); setTags(''); setFiles([]);
    setThreadType('general_correspondence');
    setSourceType(caseContext?.sourceType ?? 'none');
    setSourceReference(caseContext?.sourceReference ?? '');
    setLicenseeId(caseContext?.licenseeId ?? 'none');
  };

  const submit = async () => {
    if (!subject.trim() || !senderName.trim()) {
      toast.error('Sender name and subject are required.');
      return;
    }
    if (threadType !== 'general_correspondence' && threadType !== 'internal_discussion'
        && !normalizedSourceReference && !caseContext?.sourceId) {
      toast.error('This thread type must be linked to a case reference.');
      return;
    }
    if (applicationLinkRequested && !applicationMatch) {
      toast.error(applicationLookupError
        ? 'The application could not be checked. Retry before capturing correspondence.'
        : 'Enter a valid, accessible application number before capturing correspondence.');
      return;
    }
    setSaving(true);
    try {
      const id = await create.mutateAsync({
        subject: subject.trim(),
        summary: summary.trim() || undefined,
        sender_name: senderName.trim(),
        sender_org: senderOrg.trim() || undefined,
        sender_email: senderEmail.trim() || undefined,
        channel,
        category,
        priority,
        licensee_id: applicationLinkRequested
          ? applicationMatch?.entity_id ?? null
          : licenseeId === 'none' ? null : licenseeId,
        tags: tags.split(',').map((t) => t.trim()).filter(Boolean),
        body: body.trim() || undefined,
        thread_type: threadType,
        source_type: sourceType === 'none' ? null : sourceType,
        // An Entity case is the chosen institution itself, so the thread is linked to its record.
        source_id: caseContext?.sourceId ?? applicationMatch?.id
          ?? (sourceType === 'licensee' && licenseeId !== 'none' ? licenseeId : null),
        source_reference: applicationMatch?.application_number ?? (normalizedSourceReference || null),
        is_entity_facing: threadType !== 'internal_discussion',
        captured_inbound: capturedInbound && threadType !== 'internal_discussion',
      });

      for (const f of files) {
        await uploadCorrespondenceFile(id, f);
      }
      toast.success('Correspondence captured and routed');
      setOpen(false);
      reset();
      if (onCreated) onCreated(id);
      else navigate(`/correspondence/${id}`);
    } catch (e: any) {
      const msg = String(e?.message ?? '');
      if (msg.includes('case_not_accessible')) toast.error('You are not authorised to link a thread to this case.');
      else if (msg.includes('application_not_found')) toast.error('No accessible application matches this number.');
      else if (msg.includes('linked_case_required')) toast.error('This thread type must be linked to a case.');
      else toast.error(msg || 'Could not capture correspondence');
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>
        <Button variant={triggerVariant} data-rbac="correspondence_management.approve">
          <Inbox className="h-4 w-4 mr-2" />{triggerLabel ?? 'Capture correspondence'}
        </Button>
      </DialogTrigger>
      <DialogContent className="max-w-2xl max-h-[90vh] overflow-y-auto" aria-describedby={undefined}>
        <DialogHeader>
          <DialogTitle>{caseContext ? 'New thread on this case' : 'Capture incoming correspondence'}</DialogTitle>
        </DialogHeader>
        <div className="space-y-3">
          <div className="grid grid-cols-3 gap-3">
            <div>
              <Label className="text-xs">Thread type</Label>
              <Select value={threadType} onValueChange={(v) => setThreadType(v as ThreadType)}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  {Object.entries(THREAD_TYPE_LABELS).map(([k, l]) => (
                    <SelectItem key={k} value={k}>{l}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label className="text-xs" htmlFor="correspondence-source-type">Linked case type</Label>
              <Select value={sourceType} onValueChange={changeSourceType} disabled={!!caseContext}>
                <SelectTrigger id="correspondence-source-type"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Not linked</SelectItem>
                  <SelectItem value="application">Application</SelectItem>
                  <SelectItem value="complaint">Complaint</SelectItem>
                  <SelectItem value="return">Return</SelectItem>
                  <SelectItem value="license">Licence</SelectItem>
                  <SelectItem value="enforcement">Enforcement</SelectItem>
                  <SelectItem value="inspection">Inspection</SelectItem>
                  <SelectItem value="licensee">Entity</SelectItem>
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label className="text-xs" htmlFor="correspondence-case-reference">Case reference</Label>
              <Input
                id="correspondence-case-reference"
                value={caseTypeChosen ? sourceReference : ''}
                onChange={(e) => setSourceReference(e.target.value)}
                placeholder={caseTypeChosen ? 'e.g. APP-2026-000123' : 'Choose a case type first'}
                disabled={!caseTypeChosen}
                readOnly={!!caseContext?.sourceReference}
                aria-invalid={applicationLookupError || (applicationLinkRequested && applicationMatch === null)}
                aria-describedby={applicationLinkRequested ? 'correspondence-application-status' : undefined}
              />
              {applicationLinkRequested && (
                <div id="correspondence-application-status" className="mt-1 text-xs" aria-live="polite">
                  {applicationLoading && <p className="text-muted-foreground">Checking application…</p>}
                  {applicationLookupError && (
                    <p className="text-destructive">
                      Could not check this application.{' '}
                      <button type="button" className="underline" onClick={() => retryApplicationLookup()}>Retry</button>
                    </p>
                  )}
                  {!applicationLoading && !applicationLookupError && applicationMatch === null && (
                    <p className="text-destructive">No accessible application matches this number.</p>
                  )}
                  {applicationMatch && <p className="text-muted-foreground">Linked to {applicationMatch.application_number}.</p>}
                </div>
              )}
            </div>
          </div>

          <div className="grid grid-cols-3 gap-3">

            <div>
              <Label className="text-xs">Channel</Label>
              <Select value={channel} onValueChange={setChannel}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="email">Email</SelectItem>
                  <SelectItem value="letter">Letter (physical)</SelectItem>
                  <SelectItem value="portal">Portal</SelectItem>
                  <SelectItem value="fax">Fax</SelectItem>
                  <SelectItem value="sms">SMS</SelectItem>
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label className="text-xs">Category</Label>
              <Select value={category} onValueChange={setCategory}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  {CATEGORIES.map((c) => <SelectItem key={c} value={c}>{c}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label className="text-xs">Priority</Label>
              <Select value={priority} onValueChange={setPriority}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="low">Low</SelectItem>
                  <SelectItem value="normal">Normal</SelectItem>
                  <SelectItem value="high">High</SelectItem>
                  <SelectItem value="urgent">Urgent</SelectItem>
                </SelectContent>
              </Select>
            </div>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div><Label className="text-xs">Sender name *</Label><Input value={senderName} onChange={(e) => setSenderName(e.target.value)} placeholder="Full name" /></div>
            <div><Label className="text-xs">Sender organisation</Label><Input value={senderOrg} onChange={(e) => setSenderOrg(e.target.value)} placeholder="Institution (optional)" /></div>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div><Label className="text-xs">Sender email</Label><Input value={senderEmail} onChange={(e) => setSenderEmail(e.target.value)} placeholder="name@example.com" /></div>
            <div>
              <Label className="text-xs">Link to licensee (enables portal replies)</Label>
              {applicationLinkRequested ? (
                <>
                  <div className="flex min-h-10 items-center rounded-md border bg-muted/30 px-3 py-2 text-sm">
                    {applicationLoading
                      ? 'Waiting for application…'
                      : applicationMatch?.entity_id
                        ? applicationMatch.entity_name
                          ?? licensees.find((l: any) => l.id === applicationMatch.entity_id)?.name
                          ?? 'Institution linked to this application'
                        : applicationMatch
                          ? 'No institution linked to this application'
                          : 'Select a valid application first'}
                  </div>
                  <p className="mt-1 text-xs text-muted-foreground">The application determines the institution.</p>
                </>
              ) : (
                <>
                  <Input className="mb-1" value={licenseeQuery} onChange={(e) => setLicenseeQuery(e.target.value)} placeholder="Search entity…" />
                  <Select value={licenseeId} onValueChange={setLicenseeId}>
                    <SelectTrigger><SelectValue placeholder="Not linked" /></SelectTrigger>
                    <SelectContent>
                      <SelectItem value="none">Not linked</SelectItem>
                      {licensees.map((l: any) => (
                        <SelectItem key={l.id} value={l.id}>{l.entity_name ?? l.name ?? l.legal_name ?? l.id}</SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </>
              )}
            </div>
          </div>

          <div><Label className="text-xs">Subject *</Label><Input value={subject} onChange={(e) => setSubject(e.target.value)} placeholder="Brief subject line" /></div>
          <div><Label className="text-xs">Summary</Label><Textarea rows={2} value={summary} onChange={(e) => setSummary(e.target.value)} placeholder="Short summary of the correspondence" /></div>
          <div><Label className="text-xs">Message content</Label><Textarea rows={5} value={body} onChange={(e) => setBody(e.target.value)} placeholder="Transcribe or paste the correspondence text" /></div>
          <div><Label className="text-xs">Tags (comma separated)</Label><Input value={tags} onChange={(e) => setTags(e.target.value)} placeholder="prudential, extension" /></div>

          <div>
            <Label className="text-xs">Attachments</Label>
            <Input type="file" multiple accept={uploadAccept('any')} onChange={(e) => { void acceptPickerFiles(e.currentTarget, 'any', 'correspondence-intake').then(setFiles); }} />
            <UploadRuleNote field="correspondence-intake" />
            {files.length > 0 && (
              <ul className="mt-2 space-y-1">
                {files.map((f, i) => (
                  <li key={i} className="flex items-center gap-2 text-xs text-muted-foreground">
                    <Paperclip className="h-3 w-3" />{f.name}
                    <button type="button" onClick={() => setFiles(files.filter((_, j) => j !== i))}><X className="h-3 w-3" /></button>
                  </li>
                ))}
              </ul>
            )}
          </div>
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={() => setOpen(false)} disabled={saving}>Cancel</Button>
          <Button data-rbac="correspondence_management.approve" onClick={submit} disabled={saving || applicationLoading}>
            {saving && <Loader2 className="h-4 w-4 mr-2 animate-spin" />}Capture &amp; auto-route
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
