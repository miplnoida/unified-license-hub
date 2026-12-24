/**
 * P04 Licence Lifecycle — canonical read-model hooks.
 *
 * Every regulatory value (stage, priority, SLA, waiting-on, blockers, next
 * action, renewal window) comes from the server read models
 * (`license_case`, `license_register_page`, `license_lifecycle_work_queue`).
 * The browser renders; it never derives licence lifecycle meaning.
 */
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';

/**
 * Server-owned licence lifecycle action availability. Computed by
 * `license_lifecycle_available_actions()` — the same authority the governed
 * `license_lifecycle_action()` RPC re-validates against. The browser MUST NOT
 * infer eligibility.
 */
export interface LicenseActionInputRequirement {
  key: string;
  label: string;
  type: 'text' | 'textarea' | 'date' | 'select' | 'file';
  required: boolean;
  options?: string[];
  help?: string;
}

export interface LicenseAvailableAction {
  key: string;
  label: string;
  permission: string;
  adverse: boolean;
  requires_reason: boolean;
  blockers: Array<{ key: string; label: string; href?: string }>;
  section?: string | null;
  href?: string | null;
  matter_id?: string | null;
  matter_kind?: string | null;
  stage?: string | null;
  /** Server-declared payload schema for this step (A.9–A.13 §7). */
  input_requirements?: LicenseActionInputRequirement[];
}

export interface LicenseCaseHeaderModel {
  license_id: string;
  reference: string;
  subject: string;
  entity_id: string | null;
  case_type: string | null;
  stage: string;
  status: string;
  /** A status already decided that takes effect on a later date (a future-dated suspension). */
  pending_status?: string | null;
  pending_status_effective_date?: string | null;
  owner_id: string | null;
  owner_name: string | null;
  team: string | null;
  priority: string;
  priority_reason: string | null;
  sla_due_at: string | null;
  sla_state: string;
  waiting_on: string;
  blockers: Array<{ key: string; label: string; href?: string }>;
  next_action: { key: string; label: string; href?: string; permission?: string } | null;
  available_actions: LicenseAvailableAction[];
  last_activity_at: string | null;
  issued_at: string | null;
  valid_from: string | null;
  valid_until: string | null;
  application_id: string | null;
  sector_id: string | null;
  sub_sector_id: string | null;
  category_id: string | null;
}

export interface LicenseLifecycleMatter {
  id: string;
  license_id: string;
  matter_kind: string;
  status: string;
  title: string | null;
  reason: string | null;
  decision: string | null;
  renewal_id: string | null;
  due_at: string | null;
  waiting_on: string;
  opened_at: string;
  closed_at: string | null;
}

export interface LicenseCaseModel {
  header: LicenseCaseHeaderModel;
  policy: {
    cycle_type: string;
    period_days: number;
    grace_period_days: number;
    renewal_window_days: number;
    reminder_days: number[];
  };
  available_actions: LicenseAvailableAction[];
  counts: { open_conditions: number; overdue_conditions: number };
  open_matter: LicenseLifecycleMatter | null;
  matters: LicenseLifecycleMatter[];
  renewals: Array<Record<string, unknown>>;
  conditions: Array<Record<string, unknown>>;
  history: Array<Record<string, unknown>>;
  appeals: Array<Record<string, unknown>>;
  enforcement: Array<Record<string, unknown>>;
  audience: 'internal' | 'external';
}

export interface LicenseRegisterRow {
  license_id: string;
  license_number: string;
  entity_id: string | null;
  entity_name: string | null;
  license_type: string | null;
  status: string;
  issued_at: string | null;
  valid_from: string | null;
  valid_until: string | null;
  sla_state: string;
  days_to_expiry: number | null;
  open_conditions: number;
  overdue_conditions: number;
  open_matter_kind: string | null;
  next_action: string | null;
  total_count: number;
}

export interface LicenseLifecycleQueueRow {
  work_kind: string;
  object_type: string;
  object_id: string;
  license_id: string;
  reference: string;
  entity_id: string | null;
  entity_name: string | null;
  stage: string;
  status: string;
  priority: string;
  priority_reason: string | null;
  sla_due_at: string | null;
  sla_state: string;
  waiting_on: string;
  owner_user_id: string | null;
  owner_name: string | null;
  team: string | null;
  blocker_count: number;
  blockers: Array<{ key: string; label: string; href?: string }>;
  next_action: string | null;
  next_action_code: string | null;
  next_action_label: string | null;
  next_action_permission: string | null;
  canonical_href: string;
  last_activity_at: string | null;
  total_count: number;
}

export function useLicenseCase(licenseId: string | null | undefined, audience: 'internal' | 'external' = 'internal') {
  return useQuery({
    queryKey: ['license-case', licenseId, audience],
    enabled: !!licenseId,
    staleTime: 15_000,
    retry: false,
    queryFn: async (): Promise<LicenseCaseModel | null> => {
      const { data, error } = await supabase.rpc('license_case' as never, {
        _license_id: licenseId,
        _audience: audience,
      } as never);
      // Not this caller's case summary: show the licence without the header.
      if (error && (error as { code?: string }).code === '42501') return null;
      if (error) throw error;
      return data as unknown as LicenseCaseModel;
    },
  });
}

export interface LicenseRegisterFilters {
  search?: string | null;
  status?: string | null;
  sectorId?: string | null;
  slaState?: string | null;
  page?: number;
  pageSize?: number;
  sortBy?: string;
  sortDir?: 'asc' | 'desc';
}

export function useLicenseRegister(filters: LicenseRegisterFilters) {
  return useQuery({
    queryKey: ['license-register', filters],
    staleTime: 30_000,
    queryFn: async () => {
      const { data, error } = await supabase.rpc('license_register_page' as never, {
        _search: filters.search?.trim() ? filters.search.trim() : null,
        _status: filters.status && filters.status !== 'all' ? filters.status : null,
        _sector_id: filters.sectorId ?? null,
        _sla_state: filters.slaState && filters.slaState !== 'all' ? filters.slaState : null,
        _page: filters.page ?? 0,
        _page_size: filters.pageSize ?? 25,
        _sort_by: filters.sortBy ?? 'valid_until',
        _sort_dir: filters.sortDir ?? 'asc',
      } as never);
      if (error) throw error;
      const rows = (data as unknown as LicenseRegisterRow[]) ?? [];
      return { rows, total: rows.length ? Number(rows[0].total_count) : 0 };
    },
  });
}

export function useLicenseLifecycleQueue(params: { kinds?: string[] | null; search?: string | null; page?: number; pageSize?: number }) {
  return useQuery({
    queryKey: ['license-lifecycle-queue', params],
    staleTime: 30_000,
    queryFn: async () => {
      const { data, error } = await supabase.rpc('license_lifecycle_work_queue' as never, {
        _kinds: params.kinds && params.kinds.length ? params.kinds : null,
        _search: params.search?.trim() ? params.search.trim() : null,
        _page: params.page ?? 0,
        _page_size: params.pageSize ?? 25,
      } as never);
      if (error) throw error;
      const rows = (data as unknown as LicenseLifecycleQueueRow[]) ?? [];
      return { rows, total: rows.length ? Number(rows[0].total_count) : 0 };
    },
  });
}

export function useLicenseLifecycleQueueCounts() {
  return useQuery({
    queryKey: ['license-lifecycle-queue-counts'],
    staleTime: 30_000,
    queryFn: async (): Promise<Record<string, number>> => {
      const { data, error } = await supabase.rpc('license_lifecycle_work_queue_counts' as never, {} as never);
      if (error) throw error;
      return (data as unknown as Record<string, number>) ?? {};
    },
  });
}

/**
 * Canonical adverse-matter case (A.9–A.13). Matter spine, notices,
 * representations, formal decisions and the due-process timeline are all built
 * by `license_adverse_matter_case()`; the browser never reconstructs stage.
 */
export interface LicenseMatterTimelineEvent {
  key: string;
  label: string;
  at: string | null;
  detail: string | null;
  actor?: string | null;
  state: 'done' | 'current' | 'pending' | 'skipped';
  meta?: Record<string, unknown>;
}

export interface LicenseAdverseMatter {
  id: string;
  matter_reference: string;
  matter_kind: string;
  title: string | null;
  stage: string;
  status: string;
  source_kind: string | null;
  source_reference: string | null;
  legal_basis: string | null;
  reason: string | null;
  owner_name: string | null;
  team: string | null;
  sla_due_at: string | null;
  sla_state: string;
  waiting_on: string | null;
  opened_at: string;
  closed_at: string | null;
  effective_date: string | null;
  related_matter_reference: string | null;
  blockers: Array<{ key: string; label: string; href?: string }>;
  timeline: LicenseMatterTimelineEvent[];
  notices: Array<Record<string, any>>;
  representations: Array<Record<string, any>>;
  decisions: Array<Record<string, any>>;
}

export interface LicenseAdverseMatterCase {
  license_id: string;
  matters: LicenseAdverseMatter[];
  actions: LicenseAvailableAction[];
  decisions: Array<Record<string, any>>;
  generated_at: string;
}

export function useLicenseAdverseMatterCase(licenseId: string | null | undefined) {
  return useQuery({
    queryKey: ['license-adverse-matters', licenseId],
    enabled: !!licenseId,
    staleTime: 15_000,
    queryFn: async (): Promise<LicenseAdverseMatterCase> => {
      const { data, error } = await supabase.rpc('license_adverse_matter_case' as never, {
        _license_id: licenseId,
      } as never);
      if (error) throw error;
      return data as unknown as LicenseAdverseMatterCase;
    },
  });
}

export type LicenseLifecycleActionKey = string;

/**
 * Governed licence lifecycle mutation. `license_lifecycle_step` is the ONLY
 * browser-reachable licence lifecycle write path: it re-validates availability,
 * the server-declared input requirements and every due-process blocker before
 * delegating to the (service-role-only) executor.
 */
export function useLicenseLifecycleAction(licenseId: string | null | undefined) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (args: { actionKey: LicenseLifecycleActionKey; reason?: string | null; payload?: Record<string, unknown> }) => {
      const { data, error } = await supabase.rpc('license_lifecycle_step' as never, {
        _license_id: licenseId,
        _action_key: args.actionKey,
        _payload: (args.payload ?? {}) as never,
        _reason: args.reason ?? null,
      } as never);
      if (error) throw error;
      return data as unknown as LicenseCaseModel;
    },
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['license-case', licenseId] });
      qc.invalidateQueries({ queryKey: ['license-adverse-matters', licenseId] });
      qc.invalidateQueries({ queryKey: ['license-register'] });
      qc.invalidateQueries({ queryKey: ['license-lifecycle-queue'] });
      qc.invalidateQueries({ queryKey: ['license-lifecycle-queue-counts'] });
    },
  });
}
