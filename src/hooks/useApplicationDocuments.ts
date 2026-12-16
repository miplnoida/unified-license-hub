/**
 * Supporting-document resolver for the application Documents tab.
 *
 * Application supporting files live in several representations:
 *  - versioned store: `document_groups` -> `document_versions`, excluding
 *    groups bound to a form or field
 *  - secure store: `file_uploads` with entity_type 'application'
 *  - legacy store: `documents`
 *
 * Form-field uploads and file references in form answers deliberately do not
 * belong here; their own fields remain responsible for preview and download.
 * This hook reads the supporting sources in parallel, normalises the rows, and
 * deduplicates by physical storage path so a file never renders twice. Errors
 * are surfaced instead of being collapsed into an empty list.
 */
import { useCallback, useEffect, useState } from 'react';
import { supabase } from '@/integrations/supabase/client';

export interface ApplicationDocumentItem {
  key: string;
  fileName: string;
  documentType: string | null;
  fileSize: number | null;
  mimeType: string | null;
  createdAt: string | null;
  version: number | null;
  bucket: string;
  storagePath: string;
  /** Richness rank used when the same file surfaces from several sources. */
  rank: number;
}

const SECURE_BUCKET = 'secure-documents';
const LEGACY_BUCKET = 'documents';

function pushItem(map: Map<string, ApplicationDocumentItem>, item: ApplicationDocumentItem) {
  if (!item.storagePath) return;
  const existing = map.get(item.storagePath);
  if (!existing || item.rank > existing.rank) map.set(item.storagePath, item);
}

export function useApplicationDocuments(
  applicationId: string | undefined,
  refreshKey?: number,
) {
  const [items, setItems] = useState<ApplicationDocumentItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    if (!applicationId) {
      setItems([]);
      setLoading(false);
      return;
    }
    setLoading(true);
    setError(null);

    try {
      const [groupsRes, appUploadsRes, legacyRes] = await Promise.all([
        supabase
          .from('document_groups' as any)
          .select('id, document_type, display_name, current_version_id, form_id, field_id, created_at, updated_at')
          .eq('entity_type', 'application')
          .eq('entity_id', applicationId)
          .is('form_id', null)
          .is('field_id', null),
        supabase
          .from('file_uploads' as any)
          .select('id, file_name, file_path, file_size, mime_type, created_at')
          .eq('entity_type', 'application')
          .eq('entity_id', applicationId),
        supabase
          .from('documents' as any)
          .select('id, file_name, file_path, file_size, mime_type, created_at')
          .eq('entity_type', 'application')
          .eq('entity_id', applicationId),
      ]);

      const firstError = groupsRes.error || appUploadsRes.error || legacyRes.error;
      if (firstError) throw firstError;

      const map = new Map<string, ApplicationDocumentItem>();

      // 1. Versioned store — richest metadata (document type + version number).
      const groups = ((groupsRes.data as any[]) || []);
      if (groups.length > 0) {
        const { data: versions, error: verErr } = await supabase
          .from('document_versions' as any)
          .select(
            'id, group_id, version, bucket, storage_path, original_file_name, safe_file_name, file_size, mime_type, created_at, is_deleted',
          )
          .in('group_id', groups.map(g => g.id))
          .order('version', { ascending: false });
        if (verErr) throw verErr;

        const groupById = new Map(groups.map(g => [g.id, g]));
        const seenGroup = new Set<string>();
        for (const v of ((versions as any[]) || [])) {
          if (v.is_deleted) continue;
          const group = groupById.get(v.group_id);
          const isCurrent = group?.current_version_id === v.id || !seenGroup.has(v.group_id);
          if (!isCurrent) continue;
          seenGroup.add(v.group_id);
          pushItem(map, {
            key: `version-${v.id}`,
            fileName: v.original_file_name || v.safe_file_name || group?.display_name || 'Document',
            documentType: group?.document_type || null,
            fileSize: v.file_size ?? null,
            mimeType: v.mime_type ?? null,
            createdAt: v.created_at ?? group?.created_at ?? null,
            version: v.version ?? null,
            bucket: v.bucket || SECURE_BUCKET,
            storagePath: v.storage_path,
            rank: 3,
          });
        }
      }

      // 2. Secure supporting uploads recorded directly against the application.
      for (const u of ((appUploadsRes.data as any[]) || [])) {
        pushItem(map, {
          key: `upload-${u.id}`,
          fileName: u.file_name || 'Document',
          documentType: null,
          fileSize: u.file_size ?? null,
          mimeType: u.mime_type ?? null,
          createdAt: u.created_at ?? null,
          version: null,
          bucket: SECURE_BUCKET,
          storagePath: u.file_path,
          rank: 2,
        });
      }

      // 3. Legacy documents table.
      for (const d of ((legacyRes.data as any[]) || [])) {
        pushItem(map, {
          key: `legacy-${d.id}`,
          fileName: d.file_name || 'Document',
          documentType: null,
          fileSize: d.file_size ?? null,
          mimeType: d.mime_type ?? null,
          createdAt: d.created_at ?? null,
          version: null,
          bucket: LEGACY_BUCKET,
          storagePath: d.file_path,
          rank: 1,
        });
      }

      const merged = Array.from(map.values()).sort((a, b) => {
        const at = a.createdAt ? new Date(a.createdAt).getTime() : 0;
        const bt = b.createdAt ? new Date(b.createdAt).getTime() : 0;
        return bt - at;
      });
      setItems(merged);
    } catch (err: any) {
      setError(err?.message || 'Unable to load documents');
      setItems([]);
    } finally {
      setLoading(false);
    }
  }, [applicationId, refreshKey]);

  useEffect(() => {
    load();
  }, [load]);

  return { items, loading, error, reload: load };
}
