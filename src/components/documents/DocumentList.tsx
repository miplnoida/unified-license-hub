import { useState, useEffect } from 'react';
import { supabase } from '@/integrations/supabase/client';
import { Badge } from '@/components/ui/badge';
import { File, Loader2 } from 'lucide-react';
import { FileReviewActions } from '@/components/shared/FileReviewActions';
import { formatDateOnly } from '@/lib/datetime';

interface Doc {
  id: string;
  file_name: string;
  file_path: string;
  file_size: number;
  mime_type: string;
  created_at: string;
}

interface DocumentListProps {
  entityType: string;
  entityId: string;
}

function formatFileSize(bytes: number): string {
  if (bytes < 1024) return bytes + ' B';
  if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + ' KB';
  return (bytes / (1024 * 1024)).toFixed(1) + ' MB';
}

export function DocumentList({ entityType, entityId }: DocumentListProps) {
  const [docs, setDocs] = useState<Doc[]>([]);
  const [loading, setLoading] = useState(true);

  const loadDocs = async () => {
    setLoading(true);
    // Query both tables and merge results
    const [{ data: legacyDocs }, { data: secureDocs }] = await Promise.all([
      supabase
        .from('documents')
        .select('id, file_name, file_path, file_size, mime_type, created_at')
        .eq('entity_type', entityType)
        .eq('entity_id', entityId)
        .order('created_at', { ascending: false }),
      supabase
        .from('file_uploads')
        .select('id, file_name, file_path, file_size, mime_type, created_at')
        .eq('entity_type', entityType)
        .eq('entity_id', entityId)
        .order('created_at', { ascending: false }),
    ]);
    const all = [...(legacyDocs || []), ...(secureDocs || [])] as Doc[];
    all.sort((a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime());
    setDocs(all);
    setLoading(false);
  };

  useEffect(() => {
    loadDocs();
  }, [entityType, entityId]);

  const loadFile = async (doc: Doc): Promise<Blob> => {
    // Try secure-documents first, then documents bucket
    let result = await supabase.storage.from('secure-documents').download(doc.file_path);
    if (result.error || !result.data) {
      result = await supabase.storage.from('documents').download(doc.file_path);
    }
    if (result.error || !result.data) throw new Error('Download failed: ' + (result.error?.message || 'File not found'));
    return result.data;
  };

  if (loading) return <div className="flex items-center gap-2 text-muted-foreground"><Loader2 className="h-4 w-4 animate-spin" />Loading documents...</div>;

  if (docs.length === 0) return <p className="text-sm text-muted-foreground">No documents uploaded yet</p>;

  return (
    <div className="space-y-2">
      {docs.map(doc => (
        <div key={doc.id} className="flex items-center gap-3 p-3 rounded-lg border hover:bg-muted/50 transition-colors">
          <File className="h-5 w-5 text-muted-foreground shrink-0" />
          <div className="flex-1 min-w-0">
            <FileReviewActions
              parts={['name', 'hint']}
              file={{ name: doc.file_name, type: doc.mime_type, path: doc.file_path }}
              load={() => loadFile(doc)}
            />
            <div className="flex items-center gap-2 text-xs text-muted-foreground">
              <span>{formatFileSize(doc.file_size)}</span>
              <span>·</span>
              <span>{formatDateOnly(doc.created_at)}</span>
            </div>
          </div>
          <FileReviewActions
            parts={['actions']}
            file={{ name: doc.file_name, type: doc.mime_type, path: doc.file_path }}
            load={() => loadFile(doc)}
            buttonClassName="h-8 w-8"
            iconClassName="h-4 w-4"
          />
        </div>
      ))}
    </div>
  );
}
