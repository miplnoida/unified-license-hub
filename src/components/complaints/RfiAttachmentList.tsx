import { FileReviewActions } from '@/components/shared/FileReviewActions';
import { GuardedButton } from '@/components/auth/GuardedButton';
import { FileText } from 'lucide-react';
import { getSignedUrl } from '@/lib/secureFileUpload';
import { useRfiFileMeta } from '@/hooks/useComplaintRfis';

const fmt = (bytes: number) => {
  if (!bytes) return '';
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
};

export function RfiAttachmentList({
  fileIds,
  onRemove,
}: {
  fileIds: string[];
  onRemove?: (id: string) => void;
}) {
  const { data: files = [] } = useRfiFileMeta(fileIds);
  if (!fileIds.length) return null;

  const loadFile = async (path: string): Promise<string> => {
    const { url, error } = await getSignedUrl(path);
    if (!url) throw new Error(error ?? 'Could not open the document');
    return url;
  };

  return (
    <ul className="space-y-1">
      {files.map((f) => (
        <li key={f.id} className="flex items-center gap-2 rounded-md border px-2 py-1 text-sm">
          <FileText className="h-4 w-4 shrink-0 text-muted-foreground" />
          <FileReviewActions
            parts={['name', 'hint']}
            file={{ name: f.file_name, type: (f as { mime_type?: string | null }).mime_type, path: f.file_path }}
            load={() => loadFile(f.file_path)}
            className="flex-1"
            nameClassName="font-normal"
          />
          <span className="text-xs text-muted-foreground shrink-0">{fmt(f.file_size)}</span>
          <FileReviewActions
            parts={['actions']}
            file={{ name: f.file_name, type: (f as { mime_type?: string | null }).mime_type, path: f.file_path }}
            load={() => loadFile(f.file_path)}
          />
          {onRemove && (
            <GuardedButton module="complaint_management" action="edit" data-rbac="complaint_management.edit" variant="ghost" size="sm" className="h-7 px-2 text-xs" onClick={() => onRemove(f.id)}>
              Remove
            </GuardedButton>
          )}
        </li>
      ))}
    </ul>
  );
}
