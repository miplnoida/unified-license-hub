import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { acceptUploadFiles, uploadAccept } from '@/lib/uploadRules';
import { formatFileSize } from '@/lib/fileSize';
import { FileReviewActions } from '@/components/shared/FileReviewActions';
import { useState } from 'react';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Input } from '@/components/ui/input';
import { Download, FileText, Loader2, Upload } from 'lucide-react';
import { format } from 'date-fns';
import { toast } from 'sonner';
import { useQueryClient } from '@tanstack/react-query';
import {
  getCorrespondenceFileUrl,
  uploadCorrespondenceFile,
  type CorrespondenceAttachment,
} from '@/hooks/useCorrespondence';

export function AttachmentsPanel({
  threadId,
  attachments,
  canUpload = true,
}: {
  threadId: string;
  attachments: CorrespondenceAttachment[];
  canUpload?: boolean;
}) {
  const [busy, setBusy] = useState(false);
  const qc = useQueryClient();

  const upload = async (files: FileList | null) => {
    const accepted = await acceptUploadFiles(files, 'any', `correspondence-${threadId}`);
    if (accepted.length === 0) return;
    setBusy(true);
    try {
      for (const f of accepted) await uploadCorrespondenceFile(threadId, f);
      toast.success('Attachment uploaded');
      qc.invalidateQueries({ queryKey: ['correspondence-thread', threadId] });
    } catch (e: any) {
      toast.error(e?.message ?? 'Upload failed');
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="space-y-3">
      {attachments.length === 0 && <p className="text-sm text-muted-foreground">No attachments on this thread.</p>}
      <ul className="space-y-2">
        {attachments.map((a) => (
          <li key={a.id} className="flex items-center gap-3 rounded-md border p-2">
            <FileText className="h-4 w-4 text-muted-foreground shrink-0" />
            <div className="min-w-0 flex-1">
              <div className="flex items-center gap-2 flex-wrap">
                <FileReviewActions parts={['name']} file={{ name: a.file_name, type: (a as { mime_type?: string | null }).mime_type, path: a.storage_path }} load={() => getCorrespondenceFileUrl(a.storage_path)} className="min-w-0 flex" />
                <Badge variant="secondary" className="text-[10px]">v{a.version}</Badge>
              </div>
              <div className="text-xs text-muted-foreground">
                {formatFileSize(a.size_kb == null ? null : a.size_kb * 1024)} · uploaded by {a.uploaded_by_name ?? 'Unknown'} · {format(new Date(a.created_at), 'PPp')}
              </div>
            </div>
            <FileReviewActions parts={['hint', 'actions']} file={{ name: a.file_name, type: (a as { mime_type?: string | null }).mime_type, path: a.storage_path }} load={() => getCorrespondenceFileUrl(a.storage_path)} />
          </li>
        ))}
      </ul>

      {canUpload && (
        <div className="flex items-center gap-2 border-t pt-3">
          <Input type="file" multiple accept={uploadAccept('any')} className="max-w-sm" onChange={(e) => { const input = e.currentTarget; void upload(input.files).finally(() => { input.value = ''; }); }} disabled={busy} />
          {busy ? <Loader2 className="h-4 w-4 animate-spin" /> : <Upload className="h-4 w-4 text-muted-foreground" />}
          <span className="text-xs text-muted-foreground">Re-uploading a file with the same name creates a new version.</span>
        </div>
      )}
      {canUpload && (
        <UploadRuleNote field={`correspondence-${threadId}`} />
      )}
    </div>
  );
}
