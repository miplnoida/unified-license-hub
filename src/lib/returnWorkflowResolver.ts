import { supabase } from '@/integrations/supabase/client';

/**
 * Resolves whether a configurable approval workflow is ON for a given return.
 * Mirrors src/lib/workflowApprovalResolver.ts for applications.
 */
export interface ReturnApprovalContext {
  return: {
    id: string;
    sector_id?: string | null;
    subsector_id?: string | null;
    category_id?: string | null;
    return_configuration_id?: string | null;
    workflow_id?: string | null;
  };
}

export interface ReturnApprovalResolution {
  enabled: boolean;
  reason: 'global_disabled' | 'no_matched_workflow' | 'workflow_inactive' | 'no_steps' | 'enabled';
  globalReviewEnabled: boolean;
  matchedWorkflowId: string | null;
  stepCount: number;
}

export async function getGlobalReturnReviewEnabled(): Promise<boolean> {
  const { data } = await (supabase
    .from('site_settings' as any)
    .select('value')
    .eq('key', 'review_settings')
    .maybeSingle() as any);
  const val = (data as any)?.value?.return_review_enabled;
  // Default ON
  return val === undefined || val === null ? true : !!val;
}

export async function resolveReturnWorkflow(ctx: ReturnApprovalContext): Promise<ReturnApprovalResolution> {
  // Record-authorised projection: configuration RLS must not decide whether a return has steps.
  const { data, error } = await supabase.rpc('return_workflow_view', { _return_id: ctx.return.id });
  if (error) throw new Error(error.message || 'Unable to load the return workflow.');
  if (!data || typeof data !== 'object' || Array.isArray(data)) throw new Error('Unable to load the return workflow.');
  const row = data as Record<string, unknown>;
  const reasons: ReturnApprovalResolution['reason'][] = ['global_disabled', 'no_matched_workflow', 'workflow_inactive', 'no_steps', 'enabled'];
  if (typeof row.enabled !== 'boolean' || typeof row.global_review_enabled !== 'boolean'
    || !reasons.includes(row.reason as ReturnApprovalResolution['reason'])
    || typeof row.step_count !== 'number' || !Number.isInteger(row.step_count) || row.step_count < 0
    || (row.workflow_id !== null && typeof row.workflow_id !== 'string')) {
    throw new Error('Unable to load the return workflow.');
  }
  return {
    enabled: row.enabled,
    reason: row.reason as ReturnApprovalResolution['reason'],
    globalReviewEnabled: row.global_review_enabled,
    matchedWorkflowId: row.workflow_id as string | null,
    stepCount: row.step_count,
  };
}
