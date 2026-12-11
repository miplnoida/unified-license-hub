import { supabase } from '@/integrations/supabase/client';

export const documentNameKey = (name: string) => name.trim().normalize('NFKC').toLowerCase();

export function partitionDocumentFiles(files: File[], existingNames: string[], queuedNames: string[] = []) {
  const seen = new Set([...existingNames, ...queuedNames].map(documentNameKey));
  const accepted: File[] = [];
  const duplicates: File[] = [];
  for (const file of files) {
    const key = documentNameKey(file.name);
    if (seen.has(key)) duplicates.push(file);
    else { seen.add(key); accepted.push(file); }
  }
  return { accepted, duplicates };
}

/** Caller-scoped metadata only; never download files or change existing records. */
export async function checkSupportingDocumentDuplicates(files: File[], entityType: string, entityId?: string, queuedNames: string[] = []) {
  const queries: Array<Promise<{ data: Array<{ file_name: string }> | null; error: { message: string } | null }>> = ['documents', 'file_uploads'].map(table => {
    let query = supabase.from(table as 'documents').select('file_name').eq('entity_type', entityType);
    query = entityId ? query.eq('entity_id', entityId) : query.is('entity_id', null);
    return Promise.resolve(query);
  });
  // Application Detail also shows attachments saved inside form questions.
  if (entityType === 'application' && entityId) {
    queries.push(Promise.resolve(supabase.from('file_uploads').select('file_name').eq('entity_type', 'form_field').eq('entity_id', entityId)));
  }
  const results = await Promise.all(queries);
  if (results.some(result => result.error)) {
    throw new Error('Unable to check existing documents. Please try again before uploading.');
  }
  const names = results.flatMap(result => (result.data || []).map(row => row.file_name));
  if (entityType === 'application' && entityId) {
    // Include current versioned documents shown in the consolidated review list.
    const groups = await supabase.from('document_groups').select('id, current_version_id').eq('entity_type', entityType).eq('entity_id', entityId);
    if (groups.error) throw new Error('Unable to check existing documents. Please try again before uploading.');
    if (groups.data?.length) {
      const versions = await supabase.from('document_versions')
        .select('id, group_id, original_file_name, safe_file_name, is_deleted, version')
        .in('group_id', groups.data.map(group => group.id)).order('version', { ascending: false });
      if (versions.error) throw new Error('Unable to check existing documents. Please try again before uploading.');
      const seen = new Set<string>();
      for (const version of versions.data || []) {
        if (version.is_deleted) continue;
        const group = groups.data.find(item => item.id === version.group_id);
        if (group?.current_version_id !== version.id && seen.has(version.group_id)) continue;
        seen.add(version.group_id);
        const name = version.original_file_name || version.safe_file_name;
        if (name) names.push(name);
      }
    }
  }
  return partitionDocumentFiles(files, names, queuedNames);
}

export const duplicateDocumentWarning = (files: File[]) =>
  `${files.map(file => `“${file.name}”`).join(', ')}: a document with this filename is already uploaded or queued. Use Replace on the existing document to update it.`;