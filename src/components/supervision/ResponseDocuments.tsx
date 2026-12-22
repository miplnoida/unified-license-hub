/**
 * Documents an institution attached to its response. Each id is a document
 * group; opening one asks the server for a short-lived link, so access is
 * decided by the document rules, not by this list.
 */
import { useQuery } from '@tanstack/react-query';
import { toast } from 'sonner';
import { FileText } from 'lucide-react';
import { getVersionSignedUrl, listVersions } from '@/lib/documentVersioning';

export function ResponseDocuments({ groupIds, label = 'Documents from the institution' }: { groupIds?: string[] | null; label?: string }) {
  const ids = [...(groupIds ?? [])].sort();
  const docs = useQuery({
    queryKey: ['response-documents', ids.join(',')],
    enabled: ids.length > 0,
    queryFn: async () => {
      const out = await Promise.all(ids.map(async (id) => {
        const versions = await listVersions(id);
        return { id, version: versions[0] ?? null };
      }));
      return out;
    },
  });
  if (!ids.length) return null;
  const open = async (version: any) => {
    const url = version ? await getVersionSignedUrl(version) : null;
    if (!url) { toast.error('This document could not be opened.'); return; }
    window.open(url, '_blank', 'noopener');
  };
  return (
    <div className="text-xs" data-testid="response-documents">
      <span className="text-muted-foreground">{label}: </span>
      {docs.isLoading ? 'Loading…' : docs.isError ? <span className="text-destructive">could not be loaded</span> : (
        <span className="inline-flex flex-wrap gap-2">
          {(docs.data ?? []).map((d, i) => d.version ? (
            <button key={d.id} type="button" className="inline-flex items-center gap-1 text-primary hover:underline" onClick={() => open(d.version)}>
              <FileText className="h-3 w-3" />{d.version.file?.file_name ?? `Document ${i + 1}`}
            </button>
          ) : <span key={d.id} className="text-muted-foreground">Document {i + 1} (not available to you)</span>)}
        </span>
      )}
    </div>
  );
}
