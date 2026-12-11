import { useState } from 'react';
import { FileReviewActions } from '@/components/shared/FileReviewActions';
import { Button } from '@/components/ui/button';
import { FileText, History } from 'lucide-react';
import { supabase } from '@/integrations/supabase/client';
import { signRegistrationFile } from '@/lib/registrationFileAccess';
import { DocumentVersionHistoryDialog } from '@/components/documents/versioned/DocumentVersionHistoryDialog';

export type NormalizedAttachment = {
  name: string;
  path?: string;
  viewUrl?: string;
  downloadUrl?: string;
  type?: string;
  size?: number;
  version?: number;
  groupId?: string;
  versionId?: string;
};

export function normalizeAttachments(value: unknown): NormalizedAttachment[] {
  const arr = Array.isArray(value) ? value : value ? [value] : [];
  return arr
    .map((item): NormalizedAttachment | null => {
      if (item == null || item === '') return null;
      if (typeof item === 'string') {
        const looksLikeUrl = /^(https?:|\/)/.test(item);
        return {
          name: item.split('/').pop() || item || 'Attachment',
          viewUrl: looksLikeUrl ? item : undefined,
          downloadUrl: looksLikeUrl ? item : undefined,
        };
      }
      if (typeof item === 'object') {
        const f = item as Record<string, any>;
        const path = f.path || f.file_path || f.filePath || f.storagePath || f.storage_path || f.fullPath || f.full_path;
        const url = f.url || f.fileUrl || f.previewUrl || f.downloadUrl || f.signedUrl;
        const name =
          f.label || f.name || f.fileName || f.file_name || f.originalName || f.filename ||
          (typeof url === 'string' ? url.split('/').pop() : undefined) ||
          (typeof path === 'string' ? path.split('/').pop() : undefined) ||
          'Attachment';
        return {
          name,
          path,
          viewUrl: url,
          downloadUrl: f.downloadUrl || url,
          type: f.type || f.mimeType || f.mime_type,
          size: f.size || f.sizeBytes || f.size_bytes,
          version: typeof f.version === 'number' ? f.version : (typeof f.version === 'string' ? Number(f.version) || undefined : undefined),
          groupId: f.groupId || f.group_id || f.documentGroupId || f.document_group_id,
          versionId: f.versionId || f.version_id || f.currentVersionId || f.current_version_id,
        };
      }
      return null;
    })
    .filter((x): x is NormalizedAttachment => !!x);
}

function isSingleAttachmentObject(v: unknown): boolean {
  if (!v || typeof v !== 'object' || Array.isArray(v)) return false;
  const f = v as Record<string, any>;
  return !!(
    f.path || f.file_path || f.filePath || f.storagePath || f.storage_path || f.fullPath || f.full_path ||
    f.url || f.fileUrl || f.previewUrl || f.downloadUrl || f.signedUrl ||
    f.fileName || f.file_name || f.originalName || f.filename ||
    f.groupId || f.group_id || f.documentGroupId || f.document_group_id ||
    f.versionId || f.version_id || f.currentVersionId || f.current_version_id ||
    f.uploadId || f.upload_id || f.fileUploadId || f.file_upload_id ||
    (typeof f.name === 'string' && f.name.length > 0) ||
    (typeof f.label === 'string' && f.label.length > 0)
  );
}

export function isAttachmentValue(v: unknown): boolean {
  if (v == null || v === '') return false;
  if (Array.isArray(v)) return v.length > 0 && v.every(isAttachmentValue);
  if (isSingleAttachmentObject(v)) return true;
  return false;
}

async function resolveVersionedFilePath(att: NormalizedAttachment): Promise<string | null> {
  // Versioned uploads often store only groupId/versionId in form data.
  // document_versions carries storage_path directly; fall back to
  // file_uploads.file_path when needed.
  if (!att.groupId && !att.versionId) return null;
  try {
    let versionId = att.versionId || null;
    if (!versionId && att.groupId) {
      const { data: g } = await supabase
        .from('document_groups' as any)
        .select('current_version_id')
        .eq('id', att.groupId)
        .maybeSingle();
      versionId = (g as any)?.current_version_id || null;
    }
    if (!versionId) return null;
    const { data: v } = await supabase
      .from('document_versions' as any)
      .select('storage_path, file_upload_id')
      .eq('id', versionId)
      .maybeSingle();
    const directPath = (v as any)?.storage_path;
    if (directPath) return directPath;
    const uploadId = (v as any)?.file_upload_id;
    if (!uploadId) return null;
    const { data: f } = await supabase
      .from('file_uploads' as any)
      .select('file_path')
      .eq('id', uploadId)
      .maybeSingle();
    return (f as any)?.file_path || null;
  } catch {
    return null;
  }
}

/** Bytes of the stored file, read with the caller's own rights on every open. */
async function loadAttachmentFile(att: NormalizedAttachment): Promise<Blob | string> {
  let path = att.path || null;
  if (!path) path = await resolveVersionedFilePath(att);
  if (path) {
    for (const bucket of ['secure-documents', 'documents']) {
      const { data } = await supabase.storage.from(bucket).download(path);
      if (data) return data;
    }
    const viaCapability = await signRegistrationFile(path, 300);
    if (viaCapability) return viaCapability;
  }
  const url = att.downloadUrl || att.viewUrl;
  if (url) return url;
  throw new Error('This file is not available.');
}

function AttachmentRow({ att }: { att: NormalizedAttachment }) {
  const [historyOpen, setHistoryOpen] = useState(false);
  const canAct = !!(att.path || att.viewUrl || att.downloadUrl || att.groupId || att.versionId);
  const sizeLabel = att.size
    ? att.size < 1024 * 1024
      ? `${(att.size / 1024).toFixed(1)} KB`
      : `${(att.size / (1024 * 1024)).toFixed(1)} MB`
    : null;

  const file = { name: att.name, type: att.type, path: att.path || att.downloadUrl || att.viewUrl };
  const load = () => loadAttachmentFile(att);

  return (
    <div className="flex items-center gap-2 rounded-md border bg-muted/30 px-2 py-1.5">
      <FileText className="h-4 w-4 text-muted-foreground shrink-0" />
      <FileReviewActions parts={['name', 'hint']} file={file} load={load} disabled={!canAct} className="flex-1" nameClassName="font-normal" />
      {sizeLabel && (
        <span className="text-[10px] text-muted-foreground shrink-0">{sizeLabel}</span>
      )}
      {att.version != null && (
        <span
          className="text-[10px] uppercase tracking-wide font-medium text-muted-foreground border rounded px-1.5 py-0.5 shrink-0"
          title={`Current version v${att.version}`}
        >
          v{att.version}
        </span>
      )}
      <FileReviewActions parts={['actions']} file={file} load={load} disabled={!canAct} />
      {att.groupId && (
        <>
          <Button
            type="button"
            variant="ghost"
            size="icon"
            className="h-7 w-7"
            onClick={() => setHistoryOpen(true)}
            aria-label={`Version history for ${att.name}`}
            title="Version history"
          >
            <History className="h-3.5 w-3.5" />
          </Button>
          <DocumentVersionHistoryDialog
            open={historyOpen}
            onOpenChange={setHistoryOpen}
            groupId={att.groupId}
            groupName={att.name}
            currentVersionId={att.versionId || null}
          />
        </>
      )}
    </div>
  );
}

export function AttachmentDisplay({ value }: { value: unknown }) {
  const items = normalizeAttachments(value);
  if (items.length === 0) {
    return <span className="text-muted-foreground/60 italic text-sm">Not provided</span>;
  }
  return (
    <div className="flex flex-col gap-1.5 w-full">
      {items.map((att, i) => <AttachmentRow key={i} att={att} />)}
    </div>
  );
}
