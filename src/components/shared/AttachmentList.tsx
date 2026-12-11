import { useState, useEffect } from 'react';
import { supabase } from '@/integrations/supabase/client';
import { Button } from '@/components/ui/button';
import { File, Loader2, Paperclip } from 'lucide-react';
import { FileReviewActions } from '@/components/shared/FileReviewActions';
import { formatDateOnly } from '@/lib/datetime';
import { useAuth } from '@/contexts/AuthContext';
import { toast } from 'sonner';
import { RemoveFileButton } from '@/components/shared/RemoveFileButton';
import { ReplaceFileButton } from '@/components/shared/ReplaceFileButton';
import { replaceSupportingDocument } from '@/lib/replaceSupportingDocument';

interface Attachment {
  id: string;
  file_name: string;
  file_path: string;
  file_size: number;
  mime_type: string | null;
  created_at: string;
  source: 'documents' | 'file_uploads';
  entity_type: string;
  uploaded_by: string | null;
}

interface AttachmentListProps {
  entityType: string;
  entityId: string;
  emptyText?: string;
  className?: string;
  showHeader?: boolean;
  title?: string;
  /** Also include file_uploads rows where entity_type='form_field' and entity_id=this entityId.
   *  Useful for applications/returns to surface files uploaded inside form fields. */
  includeFormFields?: boolean;
  /** Opt-in only from an editable upload screen. Form answers are removed in their field. */
  canRemove?: boolean;
}

function formatFileSize(bytes: number): string {
  if (!bytes) return '0 B';
  if (bytes < 1024) return bytes + ' B';
  if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + ' KB';
  return (bytes / (1024 * 1024)).toFixed(1) + ' MB';
}

/**
 * Central attachment list. Reads from both legacy `documents` and secure
 * `file_uploads` tables, unifies them, and resolves downloads from either
 * `documents` or `secure-documents` storage buckets.
 */
export function AttachmentList({
  entityType,
  entityId,
  emptyText = 'No attachments uploaded yet',
  className,
  showHeader = false,
  title = 'Attachments',
  includeFormFields = false,
  canRemove = false,
}: AttachmentListProps) {
  const { user } = useAuth();
  const [items, setItems] = useState<Attachment[]>([]);
  const [loading, setLoading] = useState(true);
  const [refresh, setRefresh] = useState(0);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      setLoading(true);
      const queries: Promise<any>[] = [
        Promise.resolve(
          supabase
            .from('documents')
            .select('id, file_name, file_path, file_size, mime_type, created_at, uploaded_by, entity_type')
            .eq('entity_type', entityType)
            .eq('entity_id', entityId),
        ),
        Promise.resolve(
          supabase
            .from('file_uploads')
            .select('id, file_name, file_path, file_size, mime_type, created_at, uploaded_by, entity_type')
            .eq('entity_type', entityType)
            .eq('entity_id', entityId),
        ),
      ];
      if (includeFormFields) {
        queries.push(
          Promise.resolve(
            supabase
              .from('file_uploads')
              .select('id, file_name, file_path, file_size, mime_type, created_at, uploaded_by, entity_type')
              .eq('entity_type', 'form_field')
              .eq('entity_id', entityId),
          ),
        );
      }
      const results = await Promise.all(queries);
      if (cancelled) return;
      const [legacyRes, secureRes, formFieldRes] = results;
      const merged: Attachment[] = [
        ...(((legacyRes?.data) || []) as any[]).map(d => ({ ...d, source: 'documents' as const })),
        ...(((secureRes?.data) || []) as any[]).map(d => ({ ...d, source: 'file_uploads' as const })),
        ...(((formFieldRes?.data) || []) as any[]).map(d => ({ ...d, source: 'file_uploads' as const })),
      ].sort((a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime());
      setItems(merged);
      setLoading(false);
    })();
    return () => {
      cancelled = true;
    };
  }, [entityType, entityId, includeFormFields, refresh]);

  /** Reads the file with the signed-in user's own rights on every click. */
  const loadFile = async (att: Attachment): Promise<Blob> => {
    const primary = att.source === 'file_uploads' ? 'secure-documents' : 'documents';
    const fallback = primary === 'secure-documents' ? 'documents' : 'secure-documents';
    let res = await supabase.storage.from(primary).download(att.file_path);
    if (res.error || !res.data) res = await supabase.storage.from(fallback).download(att.file_path);
    if (res.error || !res.data) throw new Error('Unable to open file: ' + (res.error?.message || 'File not found'));
    return res.data;
  };

  const removeAttachment = async (att: Attachment) => {
    if (!canRemove || !user || att.uploaded_by !== user.id || att.entity_type !== entityType) {
      throw new Error('This document cannot be removed from this screen.');
    }
    // Detach this exact upload, not its stored bytes: a file may also be referenced
    // by saved answers or historical versions. Existing row policies decide the write.
    const { data, error } = await supabase.from(att.source).delete()
      .eq('id', att.id).eq('entity_type', entityType).eq('entity_id', entityId)
      .eq('uploaded_by', user.id).select('id');
    if (error) throw new Error(error.message);
    if (!data?.length) throw new Error('The document could not be removed. Refresh and check your access.');
    setItems(current => current.filter(item => !(item.id === att.id && item.source === att.source)));
    toast.success('Document removed from this application.');
  };

  const replaceAttachment = async (att: Attachment, file: File) => {
    if (!canRemove || !user) throw new Error('This application is not editable.');
    try {
      await replaceSupportingDocument(file, att, { userId: user.id, entityType, entityId });
      toast.success('Document replaced. The new file is queued for security scanning.');
    } finally {
      setRefresh(value => value + 1);
    }
  };

  if (loading) {
    return (
      <div className="flex items-center gap-2 text-muted-foreground text-sm">
        <Loader2 className="h-4 w-4 animate-spin" /> Loading attachments...
      </div>
    );
  }

  if (items.length === 0) {
    return <p className="text-sm text-muted-foreground">{emptyText}</p>;
  }

  return (
    <div className={className}>
      {showHeader && (
        <div className="flex items-center gap-2 mb-2">
          <Paperclip className="h-4 w-4 text-primary" />
          <span className="text-sm font-medium">{title}</span>
          <span className="text-xs text-muted-foreground">({items.length})</span>
        </div>
      )}
      <div className="space-y-2">
        {items.map(att => (
          <div
            key={`${att.source}-${att.id}`}
            className="flex flex-wrap items-center gap-3 p-3 rounded-lg border hover:bg-muted/50 transition-colors"
          >
            <File className="h-5 w-5 text-muted-foreground shrink-0" />
            <div className="flex-1 min-w-0">
              <FileReviewActions
                parts={['name', 'hint']}
                file={{ name: att.file_name, type: att.mime_type, path: att.file_path }}
                load={() => loadFile(att)}
              />
              <div className="flex items-center gap-2 text-xs text-muted-foreground">
                <span>{formatFileSize(att.file_size)}</span>
                <span>·</span>
                <span>{formatDateOnly(att.created_at)}</span>
              </div>
            </div>
            <FileReviewActions
              parts={['actions']}
              file={{ name: att.file_name, type: att.mime_type, path: att.file_path }}
              load={() => loadFile(att)}
              buttonClassName="h-8 w-8"
              iconClassName="h-4 w-4"
            />
            {canRemove && user && att.uploaded_by === user.id && att.entity_type === entityType && (
              <div className="flex shrink-0 items-center gap-1">
                <ReplaceFileButton name={att.file_name} onReplace={file => replaceAttachment(att, file)} />
                <RemoveFileButton name={att.file_name} onRemove={() => removeAttachment(att)} />
              </div>
            )}
          </div>
        ))}
      </div>
    </div>
  );
}
