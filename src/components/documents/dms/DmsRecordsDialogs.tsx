/**
 * Records-management dialogs for the Document Detail screen: reasons for holds,
 * disposal and re-checks, and adding a new version. Every dialog calls a governed
 * server command; nothing here writes to a table.
 */
import { useEffect, useRef, useState } from 'react';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { toast } from 'sonner';
import { describeDmsError } from '@/services/dms';
import { uploadNewVersion, type DmsIngestContext } from '@/services/dmsIngest';
import { ACCEPT_STRING, validateFile } from '@/lib/secureFileUpload';

type Outcome = { success: true; data: unknown } | { success: false; error: string };

export interface ReasonDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  title: string;
  description: string;
  confirmLabel: string;
  successMessage: string;
  /** Minimum length the server also enforces. */
  minLength?: number;
  reasonLabel?: string;
  withReference?: boolean;
  destructive?: boolean;
  onConfirm: (reason: string, reference: string | null) => Promise<Outcome>;
  onDone: () => void;
}

export function ReasonDialog({
  open, onOpenChange, title, description, confirmLabel, successMessage, minLength = 10,
  reasonLabel = 'Reason', withReference, destructive, onConfirm, onDone,
}: ReasonDialogProps) {
  const [reason, setReason] = useState('');
  const [reference, setReference] = useState('');
  const [touched, setTouched] = useState(false);
  const [saving, setSaving] = useState(false);

  useEffect(() => { if (open) { setReason(''); setReference(''); setTouched(false); } }, [open]);

  const tooShort = reason.trim().length < minLength;

  const confirm = async () => {
    setTouched(true);
    if (tooShort) return;
    setSaving(true);
    const res = await onConfirm(reason.trim(), reference.trim() || null);
    setSaving(false);
    if ('error' in res) { toast.error(describeDmsError(res.error)); return; }
    toast.success(successMessage);
    onOpenChange(false);
    onDone();
  };

  return (
    <Dialog open={open} onOpenChange={(next) => { if (!saving) onOpenChange(next); }}>
      <DialogContent className="max-w-lg">
        <DialogHeader>
          <DialogTitle>{title}</DialogTitle>
          <DialogDescription>{description}</DialogDescription>
        </DialogHeader>
        <div className="space-y-3">
          {withReference && (
            <div className="space-y-1.5">
              <Label htmlFor="dms-reason-reference">Case or matter reference</Label>
              <Input
                id="dms-reason-reference" value={reference} maxLength={120}
                onChange={(e) => setReference(e.target.value)} placeholder="Optional"
              />
            </div>
          )}
          <div className="space-y-1.5">
            <Label htmlFor="dms-reason-text">{reasonLabel} <span className="text-destructive">*</span></Label>
            <Textarea
              id="dms-reason-text" rows={4} value={reason} maxLength={1000}
              aria-invalid={touched && tooShort} aria-describedby="dms-reason-help"
              onChange={(e) => setReason(e.target.value)}
            />
            <p id="dms-reason-help" className={`text-xs ${touched && tooShort ? 'text-destructive' : 'text-muted-foreground'}`}>
              {touched && tooShort
                ? `Please enter at least ${minLength} characters.`
                : 'Recorded in the audit trail of this document.'}
            </p>
          </div>
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={() => onOpenChange(false)} disabled={saving}>Cancel</Button>
          <Button variant={destructive ? 'destructive' : 'default'} onClick={confirm} disabled={saving}>
            {saving ? 'Saving…' : confirmLabel}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

export function AddVersionDialog({
  open, onOpenChange, groupId, context, onDone,
}: {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  groupId: string;
  context: Pick<DmsIngestContext, 'recordType' | 'recordId'>;
  onDone: () => void;
}) {
  const fileRef = useRef<HTMLInputElement>(null);
  const [file, setFile] = useState<File | null>(null);
  const [note, setNote] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) { setFile(null); setNote(''); setError(null); if (fileRef.current) fileRef.current.value = ''; }
  }, [open]);

  const pick = (e: React.ChangeEvent<HTMLInputElement>) => {
    const chosen = e.target.files?.[0];
    if (!chosen) return;
    const check = validateFile(chosen, { field: 'add-document' });
    if (!check.valid) { setError(check.error ?? 'That file cannot be accepted.'); setFile(null); return; }
    setError(null);
    setFile(chosen);
  };

  const submit = async () => {
    if (!file) { setError('Choose the file for the new version.'); return; }
    if (note.trim().length < 5) { setError('Say briefly what changed in this version.'); return; }
    setBusy(true);
    const res = await uploadNewVersion({ file, groupId, context, changeNote: note.trim() });
    setBusy(false);
    if (res.success !== true) { setError(describeDmsError(res.error)); return; }
    toast.success(`Version ${res.data.version} added`, {
      description: 'The earlier version is kept. The new file becomes available once its file check passes.',
    });
    onOpenChange(false);
    onDone();
  };

  return (
    <Dialog open={open} onOpenChange={(next) => { if (!busy) onOpenChange(next); }}>
      <DialogContent className="max-w-lg">
        <DialogHeader>
          <DialogTitle>Add a new version</DialogTitle>
          <DialogDescription>
            The new file replaces the current one for everyday use. Earlier versions and their fingerprints are kept.
          </DialogDescription>
        </DialogHeader>
        <div className="space-y-3">
          <div className="space-y-1.5">
            <Label htmlFor="dms-version-file">File <span className="text-destructive">*</span></Label>
            <Input id="dms-version-file" ref={fileRef} type="file" accept={ACCEPT_STRING} onChange={pick} />
            <p className="text-xs text-muted-foreground">PNG, JPG, JPEG, DOC, DOCX, XLS, XLSX or PDF, up to 20 MB.</p>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="dms-version-note">What changed <span className="text-destructive">*</span></Label>
            <Textarea id="dms-version-note" rows={3} value={note} maxLength={500} onChange={(e) => setNote(e.target.value)} />
          </div>
          {error && <p role="alert" className="text-sm text-destructive">{error}</p>}
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={() => onOpenChange(false)} disabled={busy}>Cancel</Button>
          <Button onClick={submit} disabled={busy}>{busy ? 'Uploading…' : 'Add version'}</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
