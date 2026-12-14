import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { useRef, useState } from 'react';
import { Loader2, RefreshCw } from 'lucide-react';
import Swal from 'sweetalert2';
import { toast } from 'sonner';
import { Button } from '@/components/ui/button';
import { ACCEPT_STRING, validateFile } from '@/lib/secureFileUpload';
import { isUploadFormatMessage, uploadContentError } from '@/lib/uploadRules';
import { refuseSameDocumentReplacement } from '@/lib/documentReplacementName';

export function ReplaceFileButton({ name, onReplace, disabled = false }: {
  name: string; onReplace: (file: File) => Promise<void>; disabled?: boolean;
}) {
  const input = useRef<HTMLInputElement>(null);
  const pending = useRef(false);
  const [busy, setBusy] = useState(false);
  const field = `replace-${name}`;
  const replace = async (file: File) => {
    if (disabled || pending.current) return;
    pending.current = true;
    setBusy(true);
    try {
      if (await refuseSameDocumentReplacement(name, file.name, () => {
        pending.current = false;
        setBusy(false);
        input.current?.click();
      })) return;
      const validation = validateFile(file, { field });
      if (!validation.valid) {
        // A format refusal is shown below the button; the attached document is untouched.
        if (isUploadFormatMessage(validation.error)) return;
        throw new Error(validation.error);
      }
      const contentError = await uploadContentError(file);
      if (contentError) return;
      const answer = await Swal.fire({
        title: 'Replace this document?', text: `Replace "${name}" with "${file.name}"?`,
        icon: 'warning', showCancelButton: true, confirmButtonText: 'Yes, replace',
        cancelButtonText: 'Cancel', reverseButtons: true, focusCancel: true,
      });
      if (answer.isConfirmed) await onReplace(file);
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'The document could not be replaced.');
    } finally {
      pending.current = false;
      setBusy(false);
    }
  };
  return <span className="inline-flex flex-col items-end">
    <input ref={input} type="file" className="hidden" accept={ACCEPT_STRING}
      aria-label={`Replacement file for ${name}`} disabled={disabled}
      onChange={event => {
        const file = event.target.files?.[0];
        event.target.value = '';
        if (file) void replace(file);
      }} />
    <Button type="button" variant="outline" size="sm" title="Replace document"
      aria-label={`Replace ${name}`} aria-busy={busy} disabled={disabled || busy}
      className="shrink-0" onClick={() => input.current?.click()}>
      {busy ? <Loader2 className="mr-1 h-4 w-4 animate-spin" /> : <RefreshCw className="mr-1 h-4 w-4" />}Replace
    </Button>
    <UploadRuleNote field={field} hideHint className="max-w-xs text-right" />
  </span>;
}