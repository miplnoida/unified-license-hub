/**
 * Central Document Management (DMS) service layer.
 *
 * Every call goes through a governed SECURITY DEFINER RPC that enforces the
 * `document_management` permission module, confidentiality visibility, scan
 * state, legal hold and audit logging server-side. The client never mutates
 * `document_groups` / `document_versions` directly.
 */
import { supabase } from '@/integrations/supabase/client';

export type DmsConfidentiality =
  | 'public'
  | 'entity'
  | 'regulator_internal'
  | 'restricted'
  | 'confidential'
  | 'legal_privileged';

export type DmsPublicationEligibility =
  | 'not_publishable'
  | 'public_eligible'
  | 'published';

export interface DmsDocumentRow {
  id: string;
  document_reference: string | null;
  display_name: string | null;
  document_type: string | null;
  category_code: string | null;
  category_name: string | null;
  type_code: string | null;
  document_status: string | null;
  verification_status: string | null;
  acceptance_status: string | null;
  confidentiality_classification: DmsConfidentiality | null;
  publication_eligibility: DmsPublicationEligibility | null;
  publication_status: string | null;
  primary_entity_id: string | null;
  source_module: string | null;
  source_record_type: string | null;
  source_record_id: string | null;
  current_version: number | null;
  file_name: string | null;
  file_size: number | null;
  mime_type: string | null;
  bucket: string | null;
  storage_path: string | null;
  document_date: string | null;
  /** pending | applied | failed | retry_required | not_applicable */
  canonical_context_status: string | null;
  /** taxonomy_default | explicit_override | legacy_conservative | system_registered */
  classification_source: string | null;
  updated_at: string | null;
  total_count: number | null;
}

export interface DmsCurrentFileSecurity {
  file_upload_id: string | null;
  version_id: string | null;
  /** Authoritative governed scan verdict of the current file. */
  scan_status: string;
  is_quarantined: boolean;
  scan_provider: string | null;
  scanned_at: string | null;
  /** Mirrors public.dms_version_scan_clean — the server's release rule. */
  released: boolean;
  /** Plain-language outcome of the last file check. */
  scan_detail?: string | null;
  /** Fingerprint of the stored file, calculated by the server when it was checked. */
  server_fingerprint?: string | null;
}

export interface DmsDocumentDetail {
  document: Record<string, unknown>;
  category: Record<string, unknown> | null;
  type: Record<string, unknown> | null;
  retention_policy: Record<string, unknown> | null;
  /** Null when the document has no current version/file yet. */
  current_file: DmsCurrentFileSecurity | null;
  versions: Record<string, unknown>[];
  relationships: Record<string, unknown>[];
  holds: Record<string, unknown>[];
  disposal_requests?: Record<string, unknown>[];
  audit: Record<string, unknown>[];
}


type Result<T> = { success: true; data: T } | { success: false; error: string };

async function rpc<T>(fn: string, params: Record<string, unknown>): Promise<Result<T>> {
  const { data, error } = await supabase.rpc(fn as any, params as any);
  if (error) return { success: false, error: error.message };
  return { success: true, data: data as T };
}

export interface DmsSearchParams {
  entityId?: string | null;
  search?: string | null;
  categoryCode?: string | null;
  documentStatus?: string | null;
  includeArchived?: boolean;
  limit?: number;
  offset?: number;
  typeCode?: string | null;
  sourceModule?: string | null;
  confidentiality?: string | null;
  verificationStatus?: string | null;
  acceptanceStatus?: string | null;
  contextStatus?: string | null;
}

export async function searchDocuments(
  params: DmsSearchParams = {},
): Promise<Result<{ rows: DmsDocumentRow[]; total: number }>> {
  const res = await rpc<DmsDocumentRow[]>('dms_search_documents', {
    _entity_id: params.entityId ?? null,
    _search: params.search ?? null,
    _category_code: params.categoryCode ?? null,
    _document_status: params.documentStatus ?? null,
    _include_archived: params.includeArchived ?? false,
    _limit: params.limit ?? 50,
    _offset: params.offset ?? 0,
    _type_code: params.typeCode ?? null,
    _source_module: params.sourceModule ?? null,
    _confidentiality: params.confidentiality ?? null,
    _verification_status: params.verificationStatus ?? null,
    _acceptance_status: params.acceptanceStatus ?? null,
    _context_status: params.contextStatus ?? null,
  });
  if ('error' in res) return { success: false, error: res.error };
  const rows = Array.isArray(res.data) ? res.data : [];
  return { success: true, data: { rows, total: Number(rows[0]?.total_count ?? 0) } };
}

/** Documents belonging to (or linked to) one regulated entity. */
export async function listEntityDocuments(
  entityId: string,
  params: Omit<DmsSearchParams, 'entityId'> = {},
) {
  return searchDocuments({ ...params, entityId });
}

export async function getDocument(groupId: string) {
  return rpc<DmsDocumentDetail>('dms_get_document', { _group_id: groupId });
}

export interface DmsSourceContextInput {
  sourceModule?: string | null;
  sourceRecordType?: string | null;
  sourceRecordId?: string | null;
  sourceReference?: string | null;
  categoryCode?: string | null;
  typeCode?: string | null;
}

export interface DmsSourceContextResult {
  group_id: string;
  context_status: string;
  resolved_entity_id: string | null;
}

/**
 * Governed registration of a freshly uploaded document's canonical source
 * context. The server resolves the owning regulated entity itself — the client
 * never supplies an entity id — and records `canonical_context_status` so an
 * unresolved document is observable and recoverable rather than silently lost.
 * Idempotent: never creates a second document or version.
 */
export async function registerSourceContext(groupId: string, ctx: DmsSourceContextInput) {
  const res = await rpc<DmsSourceContextResult[] | DmsSourceContextResult>(
    'dms_register_source_context',
    {
      _group_id: groupId,
      _source_module: ctx.sourceModule ?? null,
      _source_record_type: ctx.sourceRecordType ?? null,
      _source_record_id: ctx.sourceRecordId ?? null,
      _source_reference: ctx.sourceReference ?? null,
      _category_code: ctx.categoryCode ?? null,
      _type_code: ctx.typeCode ?? null,
    },
  );
  if ('error' in res) return res;
  const row = Array.isArray(res.data) ? res.data[0] : res.data;
  return { success: true as const, data: row };
}

/** Link an existing (unresolved) document to its owning entity — same document, same reference. */
export async function resolveDocumentEntity(groupId: string, entityId: string) {
  return rpc<string>('dms_resolve_entity', { _group_id: groupId, _entity_id: entityId });
}

/** Retry canonical context registration for documents left pending/failed. */
export async function reconcileDocumentContext(limit = 100) {
  const res = await rpc<Array<{ examined: number; resolved: number; still_pending: number }>>(
    'dms_reconcile_context', { _limit: limit },
  );
  if ('error' in res) return res;
  const row = Array.isArray(res.data) ? res.data[0] : (res.data as any);
  return { success: true as const, data: row as { examined: number; resolved: number; still_pending: number } };
}


export interface DmsContextInput {
  categoryCode?: string | null;
  typeCode?: string | null;
  primaryEntityId?: string | null;
  sourceModule?: string | null;
  sourceRecordType?: string | null;
  sourceRecordId?: string | null;
  sourceReference?: string | null;
}

/**
 * Attach canonical classification/ownership context to a freshly registered
 * document. Defaults are derived from the category/type unless an explicit
 * override was already recorded.
 */
export async function applyDocumentContext(groupId: string, ctx: DmsContextInput) {
  return rpc<string>('dms_apply_document_context', {
    _group_id: groupId,
    _category_code: ctx.categoryCode ?? null,
    _type_code: ctx.typeCode ?? null,
    _primary_entity_id: ctx.primaryEntityId ?? null,
    _source_module: ctx.sourceModule ?? null,
    _source_record_type: ctx.sourceRecordType ?? null,
    _source_record_id: ctx.sourceRecordId ?? null,
    _source_reference: ctx.sourceReference ?? null,
  });
}

export interface DmsMetadataInput {
  displayName?: string | null;
  documentDate?: string | null;
  effectiveFrom?: string | null;
  effectiveUntil?: string | null;
  expiryDate?: string | null;
  reportingPeriodStart?: string | null;
  reportingPeriodEnd?: string | null;
  tags?: string[] | null;
  metadata?: Record<string, unknown> | null;
}

export async function updateDocumentMetadata(groupId: string, input: DmsMetadataInput) {
  return rpc<string>('dms_update_metadata', {
    _group_id: groupId,
    _display_name: input.displayName ?? null,
    _document_date: input.documentDate ?? null,
    _effective_from: input.effectiveFrom ?? null,
    _effective_until: input.effectiveUntil ?? null,
    _expiry_date: input.expiryDate ?? null,
    _reporting_period_start: input.reportingPeriodStart ?? null,
    _reporting_period_end: input.reportingPeriodEnd ?? null,
    _tags: input.tags ?? null,
    _metadata: input.metadata ?? null,
  });
}

export interface DmsClassifyInput {
  categoryCode?: string | null;
  typeCode?: string | null;
  confidentiality?: DmsConfidentiality | null;
  publicationEligibility?: DmsPublicationEligibility | null;
  retentionPolicyCode?: string | null;
}

export async function classifyDocument(groupId: string, input: DmsClassifyInput) {
  return rpc<string>('dms_classify', {
    _group_id: groupId,
    _category_code: input.categoryCode ?? null,
    _type_code: input.typeCode ?? null,
    _confidentiality: input.confidentiality ?? null,
    _publication_eligibility: input.publicationEligibility ?? null,
    _retention_policy_code: input.retentionPolicyCode ?? null,
  });
}

export async function verifyDocument(
  groupId: string,
  decision: 'verified' | 'rejected' | 'pending',
  note?: string,
) {
  return rpc<string>('dms_verify', { _group_id: groupId, _decision: decision, _note: note ?? null });
}

export async function acceptDocument(
  groupId: string,
  decision: 'accepted' | 'conditionally_accepted' | 'rejected' | 'pending',
  note?: string,
) {
  return rpc<string>('dms_accept', { _group_id: groupId, _decision: decision, _note: note ?? null });
}

export async function archiveDocument(groupId: string, reason?: string) {
  return rpc<string>('dms_archive', { _group_id: groupId, _reason: reason ?? null });
}

export async function restoreDocument(groupId: string, reason?: string) {
  return rpc<string>('dms_restore', { _group_id: groupId, _reason: reason ?? null });
}

export async function softDeleteDocument(groupId: string, reason?: string) {
  return rpc<string>('dms_soft_delete', { _group_id: groupId, _reason: reason ?? null });
}

export async function placeLegalHold(groupId: string, reason: string, reference?: string | null) {
  return rpc<string>('dms_place_hold', { _group_id: groupId, _reason: reason, _reference: reference ?? null });
}

export async function releaseLegalHold(holdId: string, reason: string) {
  return rpc<string>('dms_release_hold', { _hold_id: holdId, _reason: reason });
}

export async function proposeDisposal(groupId: string, reason: string) {
  return rpc<string>('dms_disposal_propose', { _group_id: groupId, _reason: reason });
}

export async function decideDisposal(requestId: string, decision: 'approved' | 'rejected', note: string) {
  return rpc<string>('dms_disposal_decide', { _request_id: requestId, _decision: decision, _note: note });
}

/** Ask for a failed or waiting file check to be run again. */
export async function requestFileRecheck(fileUploadId: string, reason: string) {
  return rpc<unknown>('file_upload_request_recheck', { _file_upload_id: fileUploadId, _reason: reason });
}

/**
 * Download one version. The server confirms access, release and the download right,
 * records the download, and the file store applies the same rule again.
 */
export async function downloadDocumentVersion(versionId: string): Promise<Result<{ blob: Blob; fileName: string }>> {
  const ticket = await rpc<{ bucket: string; storage_path: string; file_name: string | null }>(
    'dms_record_download', { _version_id: versionId });
  if ('error' in ticket) return ticket;
  const { data, error } = await supabase.storage.from(ticket.data.bucket).download(ticket.data.storage_path);
  if (error || !data) return { success: false, error: 'file_not_available' };
  return { success: true, data: { blob: data, fileName: ticket.data.file_name || 'document' } };
}

export async function linkDocumentToRecord(args: {
  groupId: string;
  targetType: string;
  targetId: string;
  relationshipType?: string;
  targetReference?: string | null;
}) {
  return rpc<string>('dms_link_record', {
    _group_id: args.groupId,
    _target_type: args.targetType,
    _target_id: args.targetId,
    _relationship_type: args.relationshipType ?? 'attached_to',
    _target_reference: args.targetReference ?? null,
  });
}

/**
 * Link a record chosen in the RecordPicker. The server resolves the canonical
 * target type from the picker type, re-checks that the record exists and is in
 * the caller's scope, and then applies the authoritative `dms_link_record`.
 */
export async function linkPickedRecord(args: {
  groupId: string;
  pickerType: string;
  recordId: string;
  relationshipType?: string;
}) {
  return rpc<string>('dms_link_picked_record', {
    _group_id: args.groupId,
    _picker_type: args.pickerType,
    _record_id: args.recordId,
    _relationship_type: args.relationshipType ?? 'attached_to',
  });
}

/** Human-readable messages for governed RPC failures. */
export function describeDmsError(message: string): string {
  const map: Record<string, string> = {
    not_authenticated: 'You must be signed in to perform this action.',
    target_not_found_or_out_of_scope: 'That record is no longer available to you. Please search again.',
    non_canonical_target_type: 'That record type is no longer supported for linking.',
    unsupported_record_type: 'That record type cannot be linked.',
    forbidden: 'You do not have access to this document.',
    document_not_found: 'This document no longer exists.',
    scan_not_clean: 'This file has not passed its file check yet.',
    document_on_legal_hold: 'This document is under legal hold, so this cannot be done until the hold is released.',
    document_disposed: 'This document has been disposed of and is closed.',
    hold_reason_required: 'Please give a reason of at least 10 characters.',
    disposal_reason_required: 'Please give a reason of at least 10 characters.',
    reason_required: 'Please give a reason.',
    hold_already_released: 'This hold has already been released.',
    hold_not_found: 'This hold no longer exists.',
    retention_not_set: 'Set a retention policy with an end date before proposing disposal.',
    retention_period_not_ended: 'The retention period of this document has not ended yet.',
    disposal_already_pending: 'A disposal request is already waiting for a decision.',
    disposal_already_decided: 'This disposal request has already been decided.',
    disposal_needs_second_person: 'A disposal must be decided by someone other than the person who proposed it.',
    disposal_request_not_found: 'This disposal request no longer exists.',
    invalid_retention_policy: 'That retention policy is not available.',
    invalid_document_category: 'That category is not available.',
    invalid_document_type: 'That document type is not available.',
    recheck_not_allowed: 'Only a file whose check failed or is still waiting can be checked again.',
    file_upload_not_found: 'This file no longer exists.',
    file_not_available: 'The file could not be fetched. Please try again.',
    document_governed_field: 'This can only be changed with the document actions on this page.',
    document_version_immutable: 'A stored version cannot be changed.',
    invalid_mime_type: 'That file type cannot be accepted.',
    invalid_file_size: 'That file is empty or larger than 20 MB.',
    document_required_for_new_version: 'Choose the document that should receive the new version.',
    accepted_evidence_cannot_be_deleted: 'Accepted regulatory evidence cannot be deleted.',
    cross_entity_link_forbidden: 'You do not have scope over both entities for this link.',
    forbidden_target_scope: 'You do not have access to the target record.',
    entity_reassignment_not_allowed: 'This document is already owned by another entity.',
  };
  // Checked first: "forbidden_action_x" also contains the word "forbidden".
  if (message.includes('forbidden_action_manage_retention')) {
    return 'Changing the retention policy needs the retention right. Leave it unchanged or ask a records officer.';
  }
  if (message.includes('forbidden_action_')) {
    return 'You do not have permission to perform this document action.';
  }
  const key = Object.keys(map).find((k) => message.includes(k));
  if (key) return map[key];
  if (/module switched off/i.test(message)) return 'This module is switched off.';
  // An already plain sentence passes through; raw database text never reaches the screen.
  return /^[A-Z]/.test(message) ? message : 'This action could not be completed. Please try again.';
}
