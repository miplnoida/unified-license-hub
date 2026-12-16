import { useState } from 'react';
import { AnswerFile } from '@/components/form-renderer/AnswerDisplay';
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

  const file = { name: att.name, type: att.type, path: att.path || att.downloadUrl || att.viewUrl };
  const load = () => loadAttachmentFile(att);

  return (
    <AnswerFile
      file={file} load={load} disabled={!canAct} size={att.size} version={att.version}
      onHistory={att.groupId ? () => setHistoryOpen(true) : undefined}
    >
      {att.groupId && (
        <DocumentVersionHistoryDialog
          open={historyOpen}
          onOpenChange={setHistoryOpen}
          groupId={att.groupId}
          groupName={att.name}
          currentVersionId={att.versionId || null}
        />
      )}
    </AnswerFile>
  );
}

export function AttachmentDisplay({ value }: { value: unknown }) {
  const items = normalizeAttachments(value);
  if (items.length === 0) {
    return <span className="text-sm font-normal italic text-muted-foreground/80">Not provided</span>;
  }
  return (
    <div className="flex flex-col gap-1.5 w-full">
      {items.map((att, i) => <AttachmentRow key={i} att={att} />)}
    </div>
  );
}
