/**
 * Document Versioning service for Form Management.
 *
 * Wraps the existing secure-documents bucket + file_uploads table with a
 * versioned document_groups / document_versions / document_action_logs model.
 *
 * No service role is used on the client. All access is RLS-enforced.
 */
import { supabase } from '@/integrations/supabase/client';
import { accessCheckedFileUrl } from '@/lib/accessCheckedFile';
import { validateFile, ACCEPT_STRING, MAX_FILE_SIZE } from '@/lib/secureFileUpload';
import { uploadContentError } from '@/lib/uploadRules';
import { registerSourceContext, type DmsSourceContextInput } from '@/services/dms';
import { deriveDmsContext } from '@/lib/dmsContext';


export { ACCEPT_STRING, MAX_FILE_SIZE };

const BUCKET = 'secure-documents';
const SIGNED_URL_EXPIRY = 300;

export interface DocGroupRef {
  groupId: string;
  versionId: string;
  version: number;
  fileUploadId: string;
}

export interface BatchUploadItem {
  file: File;
  documentType: string;
  displayName?: string;
  documentLabel?: string;
  /** If supplied, file is added as a new version of this existing group. */
  groupId?: string;
  changeNote?: string;
  formId?: string;
  fieldId?: string;
  submissionId?: string;
}

export interface BatchUploadResult {
  fileName: string;
  success: boolean;
  groupId?: string;
  versionId?: string;
  version?: number;
  error?: string;
}

function sanitize(name: string): string {
  return name.replace(/[^a-zA-Z0-9._-]/g, '_');
}

function safeDocType(documentType: string): string {
  return documentType.replace(/[^a-zA-Z0-9._-]/g, '_').toLowerCase() || 'document';
}

async function sha256Hex(file: File): Promise<string | null> {
  try {
    const buf = await file.arrayBuffer();
    const hash = await crypto.subtle.digest('SHA-256', buf);
    return Array.from(new Uint8Array(hash))
      .map(b => b.toString(16).padStart(2, '0')).join('');
  } catch {
    return null;
  }
}

async function uploadPhysicalFile(params: {
  file: File;
  userId: string;
  entityType: string;
  entityId: string | null;
  documentType: string;
  groupId: string;
  version: number;
}): Promise<
  | { ok: true; filePath: string; safeName: string; ext: string; checksum: string | null }
  | { ok: false; error: string }
> {
  const { file, userId, entityType, entityId, documentType, groupId, version } = params;
  const ext = '.' + (file.name.split('.').pop()?.toLowerCase() || 'bin');
  const safeName = sanitize(file.name);
  // Storage RLS requires the first folder segment to match auth.uid().
  // The second segment locks this workflow to Form Management uploads so the
  // server-side RPC can validate the path before inserting metadata.
  const filePath =
    `${userId}/form-management/${safeDocType(entityType)}/${entityId || 'general'}/${safeDocType(documentType)}/${groupId}/v${version}/${Date.now()}-${safeName}`;

  const { error: uploadError } = await supabase.storage
    .from(BUCKET)
    .upload(filePath, file, { cacheControl: '3600', upsert: false });
  if (uploadError) return { ok: false, error: uploadError.message };

  const checksum = await sha256Hex(file);
  return { ok: true, filePath, safeName, ext, checksum };
}

/**
 * Upload a file as a new version of a (new or existing) logical document.
 * The SECURITY DEFINER RPC `create_document_version_metadata` atomically:
 *   - validates the caller is signed in,
 *   - validates the storage object exists under `{auth.uid()}/form-management/…`,
 *   - finds-or-creates the document_groups row (RLS-aware),
 *   - records a `file_uploads` row stamped with `auth.uid()` (bypassing the
 *     direct INSERT path so we never bump into the per-row RLS check),
 *   - allocates the next version number,
 *   - inserts the document_versions row with full metadata,
 *   - updates current_version_id,
 *   - writes a document_action_logs entry.
 */
export async function uploadVersionedDocument(args: {
  file: File;
  userId: string;
  entityType: string;
  entityId?: string | null;
  documentType: string;
  documentLabel?: string;
  displayName?: string;
  changeNote?: string;
  formId?: string;
  fieldId?: string;
  submissionId?: string;
  /** If supplied, force a new version on this group instead of find-or-create. */
  groupId?: string;
  /**
   * Optional canonical DMS context. When supplied, the registered document is
   * classified and linked to its owning entity / source record through the
   * governed `dms_apply_document_context` RPC. Failures here never fail the
   * upload — the physical document is already safely registered.
   */
  dmsContext?: DmsSourceContextInput;
}): Promise<{ success: true; data: DocGroupRef } | { success: false; error: string }> {

  const validation = validateFile(args.file);
  if (!validation.valid) {
    return { success: false, error: validation.error || 'Invalid file' };
  }
  const contentError = await uploadContentError(args.file);
  if (contentError) return { success: false, error: contentError };

  // The storage object + every metadata row must be stamped with the live
  // backend session id (auth.uid()), not the caller's profile id. The two
  // diverge in some portal contexts (e.g. pre-licensee profiles).
  const { data: authData } = await supabase.auth.getUser();
  const authUid = authData?.user?.id;
  if (!authUid) {
    return { success: false, error: 'You must be signed in to upload documents' };
  }
  const effectiveUserId = authUid;

  // Probe for an existing matching group so the storage path uses a stable id;
  // if none exists yet we mint a provisional uuid for the path and the RPC
  // creates the real group row atomically using the same logical key.
  // IMPORTANT: for a multi-file form field, the logical-document key MUST
  // include the original file name. Without it, distinct files uploaded into
  // the same field collapse into one shared group, and re-uploading any single
  // file versions every file in the field. Matching display_name = file.name
  // keeps each file as its own document (image-1.png -> group A,
  // image-2.png -> group B), while re-uploading a same-named file appends a
  // new version to that file's group only.
  let stagingGroupId = args.groupId;
  if (!stagingGroupId) {
    const { data: existing } = await supabase
      .from('document_groups' as any)
      .select('id')
      .eq('entity_type', args.entityType)
      .eq('document_type', args.documentType)
      .eq('owner_id', effectiveUserId)
      .eq('form_id', args.formId || '')
      .eq('field_id', args.fieldId || '')
      .eq('display_name', args.file.name)
      .maybeSingle();
    stagingGroupId = (existing as any)?.id || crypto.randomUUID();
  }

  // Provisional version number for the storage path; the RPC is the source
  // of truth for the persisted version.
  const { data: maxRow } = await supabase
    .from('document_versions' as any)
    .select('version')
    .eq('group_id', stagingGroupId)
    .order('version', { ascending: false })
    .limit(1)
    .maybeSingle();
  const provisional = ((maxRow as any)?.version || 0) + 1;

  const physical = await uploadPhysicalFile({
    file: args.file,
    userId: effectiveUserId,
    entityType: args.entityType,
    entityId: args.entityId || null,
    documentType: args.documentType,
    groupId: stagingGroupId,
    version: provisional,
  });
  if (physical.ok !== true) {
    return { success: false, error: (physical as { ok: false; error: string }).error };
  }

  const { data: rpcData, error: rpcErr } = await supabase.rpc(
    'create_document_version_metadata' as any,
    {
      _entity_type: args.entityType,
      _entity_id: args.entityId || null,
      _document_type: args.documentType,
      _document_label: args.documentLabel || args.displayName || args.file.name,
      _form_id: args.formId || null,
      _field_id: args.fieldId || null,
      _submission_id: args.submissionId || null,
      _bucket: BUCKET,
      _storage_path: physical.filePath,
      // null lets the RPC mint the file_uploads id under SECURITY DEFINER so
      // we never hit the per-row "auth.uid() = uploaded_by" RLS check from
      // the client.
      _file_upload_id: null,
      _original_file_name: args.file.name,
      _safe_file_name: physical.safeName,
      _file_size: args.file.size,
      _mime_type: args.file.type,
      _extension: physical.ext,
      _checksum: physical.checksum,
      _metadata: { display_name: args.displayName || args.file.name },
      _change_note: args.changeNote || null,
      _group_id: args.groupId || null,
    } as any,
  );

  if (rpcErr || !rpcData || (Array.isArray(rpcData) && rpcData.length === 0)) {
    await supabase.storage.from(BUCKET).remove([physical.filePath]);
    return { success: false, error: rpcErr?.message || 'Failed to register version' };
  }

  const row = Array.isArray(rpcData) ? rpcData[0] : rpcData;
  const groupId = (row as any).document_upload_id as string;

  // Canonical DMS registration. Always attempted: the register is the single
  // source of truth for logical documents, and each upload is one logical
  // document (two files in one multi-file field remain two documents).
  // The entity is resolved server-side; a failure here leaves the document with
  // canonical_context_status 'pending' so it is picked up by reconciliation —
  // it never fails the upload and never fabricates an owning entity.
  const derived = deriveDmsContext({
    entityType: args.entityType,
    entityId: args.entityId ?? null,
    submissionId: args.submissionId ?? null,
    categoryCode: args.dmsContext?.categoryCode ?? null,
    typeCode: args.dmsContext?.typeCode ?? null,
    sourceReference: args.dmsContext?.sourceReference ?? null,
  });
  const ctxInput = derived || args.dmsContext ? {
    ...(derived ?? {}),
    ...(args.dmsContext ?? {}),
  } : null;
  if (ctxInput) {
    const ctx = await registerSourceContext(groupId, ctxInput);
    if ('error' in ctx) {
      console.warn('[dms] canonical context registration deferred', groupId, ctx.error);
    }
  }


  return {
    success: true,
    data: {
      groupId,
      versionId: (row as any).document_version_id,
      version: (row as any).version_number,
      fileUploadId: (row as any).document_version_id, // back-compat: callers only need a stable id
    },
  };
}



// Back-compat shims (older callers and tests)
export async function uploadNewDocument(args: Parameters<typeof uploadVersionedDocument>[0]) {
  return uploadVersionedDocument(args);
}
export async function uploadNewVersion(args: {
  groupId: string; file: File; userId: string; changeNote?: string;
}) {
  // Look up the group's logical keys so the storage path is consistent.
  const { data: g } = await supabase
    .from('document_groups' as any)
    .select('entity_type, entity_id, document_type, document_label, form_id, field_id, submission_id')
    .eq('id', args.groupId)
    .maybeSingle();
  return uploadVersionedDocument({
    file: args.file,
    userId: args.userId,
    entityType: (g as any)?.entity_type || 'unknown',
    entityId: (g as any)?.entity_id || null,
    documentType: (g as any)?.document_type || 'document',
    documentLabel: (g as any)?.document_label,
    formId: (g as any)?.form_id,
    fieldId: (g as any)?.field_id,
    submissionId: (g as any)?.submission_id,
    changeNote: args.changeNote,
    groupId: args.groupId,
  });
}

/**
 * Batch upload. Each file is validated and uploaded independently — a single
 * failure never aborts the batch.
 */
export async function batchUploadDocuments(args: {
  userId: string;
  entityType: string;
  entityId?: string | null;
  items: BatchUploadItem[];
}): Promise<BatchUploadResult[]> {
  const results: BatchUploadResult[] = [];
  for (const item of args.items) {
    try {
      const r = await uploadVersionedDocument({
        file: item.file,
        userId: args.userId,
        entityType: args.entityType,
        entityId: args.entityId,
        documentType: item.documentType,
        documentLabel: item.documentLabel,
        displayName: item.displayName,
        changeNote: item.changeNote,
        formId: item.formId,
        fieldId: item.fieldId,
        submissionId: item.submissionId,
        groupId: item.groupId,
      });
      results.push(
        r.success === true
          ? { fileName: item.file.name, success: true, ...(r as { success: true; data: DocGroupRef }).data }
          : { fileName: item.file.name, success: false, error: (r as { success: false; error: string }).error },
      );
    } catch (err: any) {
      results.push({ fileName: item.file.name, success: false, error: err?.message || 'Unknown error' });
    }
  }
  // Best-effort batch summary log on each unique group touched
  const groupIds = Array.from(new Set(results.filter(r => r.success && r.groupId).map(r => r.groupId!)));
  for (const gid of groupIds) {
    await supabase.rpc('log_document_batch_action' as any, {
      _group_id: gid,
      _action: 'batch_uploaded',
      _details: {
        files: results.filter(r => r.groupId === gid).map(r => ({ name: r.fileName, success: r.success, version: r.version })),
      },
    } as any);
  }
  return results;
}

// -------- Query helpers --------

export interface DocumentGroupRow {
  id: string;
  entity_type: string;
  entity_id: string | null;
  document_type: string;
  display_name: string | null;
  owner_id: string;
  current_version_id: string | null;
  created_at: string;
  updated_at: string;
}

export interface DocumentVersionRow {
  id: string;
  group_id: string;
  version: number;
  file_upload_id: string;
  uploaded_by: string;
  change_note: string | null;
  created_at: string;
  file?: {
    file_name: string;
    file_size: number;
    mime_type: string;
    file_path: string;
  } | null;
}

export async function listGroupsForEntity(entityType: string, entityId: string | null) {
  let q = supabase.from('document_groups' as any).select('*').eq('entity_type', entityType);
  q = entityId ? q.eq('entity_id', entityId) : q.is('entity_id', null);
  const { data, error } = await q.order('created_at', { ascending: false });
  if (error) throw error;
  return (data || []) as unknown as DocumentGroupRow[];
}

export async function listVersions(groupId: string): Promise<DocumentVersionRow[]> {
  const { data: versions, error } = await supabase
    .from('document_versions' as any)
    .select('*')
    .eq('group_id', groupId)
    .order('version', { ascending: false });
  if (error) throw error;

  const ids = (versions || []).map((v: any) => v.file_upload_id);
  if (ids.length === 0) return [];
  const { data: files } = await supabase
    .from('file_uploads' as any)
    .select('id, file_name, file_size, mime_type, file_path')
    .in('id', ids);
  const fileMap = new Map<string, any>((files || []).map((f: any) => [f.id, f]));
  return (versions || []).map((v: any) => ({ ...v, file: fileMap.get(v.file_upload_id) || null }));
}

export async function listActionLogs(groupId: string) {
  const { data, error } = await supabase
    .from('document_action_logs' as any)
    .select('*')
    .eq('group_id', groupId)
    .order('created_at', { ascending: false });
  if (error) throw error;
  return data || [];
}

export async function getVersionSignedUrl(version: DocumentVersionRow): Promise<string | null> {
  if (!version.file?.file_path) return null;
  const { data, error } = await accessCheckedFileUrl(BUCKET, version.file.file_path);
  if (error || !data) return null;

  // Best-effort action log; don't fail the download if RLS blocks the insert.
  const { data: user } = await supabase.auth.getUser();
  if (user.user) {
    await supabase.from('document_action_logs' as any).insert({
      group_id: version.group_id,
      version_id: version.id,
      actor_id: user.user.id,
      action: 'download',
      details: { version: version.version },
    } as any);
  }
  return data.signedUrl;
}

export async function softDeleteVersion(version: DocumentVersionRow): Promise<boolean> {
  const { error } = await supabase
    .from('document_versions' as any)
    .update({ is_deleted: true } as any)
    .eq('id', version.id);
  if (error) return false;
  const { data: user } = await supabase.auth.getUser();
  if (user.user) {
    await supabase.from('document_action_logs' as any).insert({
      group_id: version.group_id,
      version_id: version.id,
      actor_id: user.user.id,
      action: 'delete',
      details: { version: version.version },
    } as any);
  }
  return true;
}
