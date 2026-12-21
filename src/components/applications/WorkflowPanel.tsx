import { useEffect, useMemo, useState } from 'react';
import { fetchProfileNames } from '@/lib/profileNames';
import { formatDateTime } from '@/lib/datetime';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Textarea } from '@/components/ui/textarea';
import { Label } from '@/components/ui/label';
import { Separator } from '@/components/ui/separator';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription } from '@/components/ui/dialog';
import { Accordion, AccordionItem, AccordionTrigger, AccordionContent } from '@/components/ui/accordion';
import { cn } from '@/lib/utils';
import { useWorkflow, useWorkflowSteps, useWorkflowInstances, describeWorkflowActionFailure, type WorkflowActionType } from '@/hooks/useWorkflowEngine';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useAuth } from '@/contexts/AuthContext';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { supabase } from '@/integrations/supabase/client';
import { ROLE_LABELS, type AppRole } from '@/types/platform';
import {
  CheckCircle, XCircle, ArrowUp, ArrowDown, ArrowRight, Shield, Loader2, Clock, Copy,
  CircleDot, Circle, AlertTriangle, PauseCircle, MessageSquare, User as UserIcon,
} from 'lucide-react';
import { toast } from 'sonner';
import { Link } from 'react-router-dom';
import { PRIMARY_USER_REQUIRED_TEXT, webUsersTabPath } from '@/lib/institutionPrimaryUser';
import { isRemarksRequired, hasNoAllowedActions, REMARKS_REQUIRED_ACTIONS } from '@/lib/workflowActionFilter';
import { pendingStepMessage } from '@/lib/workflowPendingLabel';

import { WORKFLOW_SIGNATURE_CAPTURE_ENABLED } from '@/lib/workflowSignatureCapture';
import { useStepActions, type StepAction } from '@/hooks/useStepActions';
import { WorkflowActionPreviewDialog, type ActionNotificationOverride } from '@/components/applications/WorkflowActionPreviewDialog';
import { SlaStatusBadge, SlaProgressPanel } from '@/components/workflows/SlaIndicator';
import { useWorkflowSLA } from '@/hooks/useWorkflowSLA';
import { SlaStageTimeline } from '@/components/workflows/SlaStageTimeline';

import { LegalComplianceNotesSection } from '@/components/applications/LegalComplianceNotesSection';
import { LegalReferralPanel } from '@/components/applications/LegalReferralPanel';
import { useIsLegalComplianceUser } from '@/hooks/useApplicationLegalNotes';

function StepSlaBadge({
  startedAt,
  slaHours,
  warningPct,
  escalationAfterHours,
  paused,
  pauseSeconds,
  pausedSince,
}: {
  startedAt: string | null;
  slaHours: number | null;
  warningPct: number | null;
  escalationAfterHours: number | null;
  paused: boolean;
  pauseSeconds?: number | null;
  pausedSince?: string | null;
}) {
  const sla = useWorkflowSLA({
    startedAt,
    slaHours,
    warningThresholdPercent: warningPct,
    escalationAfterHours,
    paused,
    pauseSeconds,
    pausedSince,
  });
  if (sla.status === 'unknown') return null;
  return <SlaStatusBadge sla={sla} />;
}


interface CanActResult {
  can_act: boolean;
  reason: string;
  step_id: string | null;
  step_name: string | null;
  required_role_id: string | null;
  required_role_name: string | null;
  required_system_role: string | null;
  legacy_approver_role: string | null;
  actor_system_roles: string[];
  actor_dynamic_role_ids: string[];
  allowed_actions: WorkflowActionType[];
  is_internal?: boolean;
  is_first_step?: boolean;
  is_last_step?: boolean;
  can_add_remark?: boolean;
  can_reject?: boolean;
  can_forward?: boolean;
  can_approve?: boolean;
  can_send_back?: boolean;
  can_escalate?: boolean;
  can_request_resubmission?: boolean;
  can_return_for_correction?: boolean;
  can_request_more_info?: boolean;
}

function useCanActOnStep(userId: string | undefined, stepId: string | undefined) {
  return useQuery({
    queryKey: ['user_can_act_on_workflow_step', userId, stepId],
    enabled: !!userId && !!stepId,
    queryFn: async (): Promise<CanActResult | null> => {
      const { data, error } = await supabase.rpc('user_can_act_on_workflow_step' as any, {
        _user_id: userId!,
        _step_id: stepId!,
      });
      if (error) {
        console.warn('user_can_act_on_workflow_step RPC failed:', error);
        return null;
      }
      return data as unknown as CanActResult;
    },
    staleTime: 30_000,
  });
}

function useDynamicRolesMap() {
  return useQuery({
    queryKey: ['dynamic-roles-map'],
    queryFn: async () => {
      const { data } = await supabase.from('roles' as any).select('id, name');
      const map: Record<string, string> = {};
      ((data as any[]) || []).forEach(r => { if (r.id) map[r.id] = r.name; });
      return map;
    },
    staleTime: 5 * 60_000,
  });
}

interface ActionRecord {
  id: string;
  step_id: string | null;
  actor_id: string | null;
  action_type: string;
  action: string;
  comments: string | null;
  created_at: string;
  signature_data_url?: string | null;
}

type WorkflowEntity = 'application' | 'registration';

function useEntityActions(entityType: WorkflowEntity, entityId: string) {
  return useQuery({
    queryKey: ['approval_actions', entityType, entityId],
    enabled: !!entityId,
    queryFn: async () => {
      const filterCol = entityType === 'application' ? 'application_id' : 'entity_id';
      let query = supabase
        .from('approval_actions')
        .select('id, step_id, actor_id, action_type, action, comments, created_at, entity_type, entity_id, application_id, signature_data_url')
        .order('created_at', { ascending: true });
      query = entityType === 'application'
        ? query.eq('application_id', entityId)
        : query.eq('entity_type', 'registration').eq('entity_id', entityId);
      const { data, error } = await query;
      if (error) {
        console.warn('approval_actions fetch failed:', error);
        return [] as ActionRecord[];
      }
      return ((data || []) as any[]).map(r => ({
        id: r.id, step_id: r.step_id, actor_id: r.actor_id,
        action_type: r.action_type, action: r.action,
        comments: r.comments, created_at: r.created_at,
        signature_data_url: r.signature_data_url ?? null,
      })) as ActionRecord[];
    },
    staleTime: 15_000,
  });
}


function useActorsMap(actorIds: string[]) {
  const key = useMemo(() => Array.from(new Set(actorIds.filter(Boolean))).sort(), [actorIds]);
  return useQuery({
    queryKey: ['workflow_panel_actors', key],
    enabled: key.length > 0,
    queryFn: async () => {
      // Secure resolver: covers staff and external (applicant) identities so
      // actor lines never fall back to "Unknown user" for reviewer roles.
      const { data } = await supabase.rpc('resolve_user_display_names' as any, { _ids: key });
      const map: Record<string, { name: string; email: string | null }> = {};
      ((data as any[]) || []).forEach((p: any) => {
        map[p.id] = { name: p.display_name || p.email || 'Unknown user', email: p.email };
      });
      return map;
    },
    staleTime: 5 * 60_000,
  });
}

const ACTION_LABELS: Record<string, string> = {
  approve: 'Approved',
  reject: 'Rejected',
  send_back: 'Sent back',
  escalate: 'Escalated',
  request_resubmission: 'Requested resubmission',
  return_for_correction: 'Returned for correction',
  request_more_info: 'Requested more information',
  remark: 'Remark added',
  save_comment: 'Comment added',
  comment: 'Comment added',
  reassign: 'Reassigned',
  delegate: 'Delegated',
  withdraw: 'Withdrawn',
  acknowledge: 'Acknowledged',
};

/**
 * Last-resort humaniser. No raw technical key (e.g. `save_comment`) may ever
 * reach the UI — unknown keys are rendered as sentence-case words.
 */
export function humanizeActionKey(key: string): string {
  const words = String(key || '')
    .replace(/[_\-.]+/g, ' ')
    .replace(/([a-z0-9])([A-Z])/g, '$1 $2')
    .trim()
    .toLowerCase();
  if (!words) return 'Action';
  return words.charAt(0).toUpperCase() + words.slice(1);
}

function actionLabel(actionType: string) {
  return ACTION_LABELS[actionType] || humanizeActionKey(actionType);
}

function actionSuccessMessage(actionType: WorkflowActionType, isFinalApprove: boolean, entityNoun: string): string {
  const Noun = entityNoun.charAt(0).toUpperCase() + entityNoun.slice(1);
  if (actionType === 'approve') return isFinalApprove ? `${Noun} approved.` : `${Noun} forwarded to the next review step.`;
  if (actionType === 'reject') return `${Noun} rejected.`;
  if (actionType === 'send_back') return `${Noun} sent back.`;
  if (actionType === 'escalate') return `${Noun} escalated.`;
  if (actionType === 'request_resubmission') return 'Resubmission requested.';
  if (actionType === 'return_for_correction') return `${Noun} returned for correction.`;
  if (actionType === 'request_more_info') return 'More information requested.';
  return `Action recorded: ${actionLabel(actionType)}`;
}

function remarksRequiredMessage(actionType: WorkflowActionType, entityNoun: string): string {
  switch (actionType) {
    case 'reject': return `Remarks are required to reject this ${entityNoun}.`;
    case 'request_resubmission': return 'Remarks are required to request resubmission.';
    case 'return_for_correction': return 'Remarks are required to return for correction.';
    case 'request_more_info': return 'Remarks are required to request more information.';
    case 'approve': return 'Remarks are required for this approval.';
    default: return 'Remarks are required for this action.';
  }
}

async function safeCopy(text: string, successMsg: string) {
  try {
    await navigator.clipboard.writeText(text);
    toast.success(successMsg);
  } catch {
    toast.error('Unable to copy to clipboard. Please copy manually.');
  }
}

interface Props {
  applicationId: string;
  workflowId: string | null;
  workflowEnabled: boolean;
  applicationStatus: string;
  onStatusChange?: () => void;
  /** Entity behind this workflow. Defaults to 'application' for backward compat. */
  entityType?: WorkflowEntity;
  /** Display noun for messages/titles ('application' or 'registration'). Defaults from entityType. */
  entityNoun?: string;
  /** Application submission time; used as the first-step SLA clock start. */
  applicationSubmittedAt?: string | null;
  applicationCreatedAt?: string | null;
}

export function WorkflowPanel({ applicationId, workflowId, workflowEnabled, applicationStatus, onStatusChange, entityType = 'application', entityNoun, applicationSubmittedAt, applicationCreatedAt }: Props) {
  if (!workflowEnabled) return null;
  return (
    <WorkflowPanelContent
      applicationId={applicationId}
      workflowId={workflowId}
      applicationStatus={applicationStatus}
      onStatusChange={onStatusChange}
      entityType={entityType}
      entityNoun={entityNoun ?? (entityType === 'registration' ? 'registration' : 'application')}
      applicationSubmittedAt={applicationSubmittedAt}
      applicationCreatedAt={applicationCreatedAt}
    />
  );
}

function WorkflowPanelContent({ applicationId, workflowId, applicationStatus, onStatusChange, entityType, entityNoun, applicationSubmittedAt, applicationCreatedAt }: Omit<Props, 'workflowEnabled'> & { entityType: WorkflowEntity; entityNoun: string }) {
  const { user } = useAuth();
  const { isInternal: internalAudience, isLoading: audienceLoading } = useUserDynamicPermissions();
  const [comment, setComment] = useState('');
  const [processingAction, setProcessingAction] = useState<string | null>(null);
  const processing = processingAction !== null;
  const [approvalResult, setApprovalResult] = useState<{
    license_number?: string;
    primary_user_required?: boolean;
    licensee_id?: string | null;
    provisioning_warning?: string | null;
    /** Renewal or other post-licence request: an existing licence was updated, none was issued. */
    post_license?: boolean;
  } | null>(null);

  // Module access never identifies the staff audience. Actions remain governed
  // by user_can_act_on_workflow_step and the existing transition commands.
  const isInternal = !!user && !audienceLoading && internalAudience;
  const {
    data: instances = [],
    isLoading: instancesLoading,
    error: instancesError,
    refetch: refetchInstances,
  } = useWorkflowInstances(entityType, applicationId);

  const { data: actions = [] } = useEntityActions(entityType, applicationId);
  // Source of truth: the workflow_id pinned on the active/paused workflow_instance,
  // falling back to the application's workflow_id. This ensures the UI renders
  // the same steps the runtime engine is actually executing (e.g. a 4-step
  // workflow), even if applications.workflow_id was left pointing at a stale
  // 2-step workflow after a version/assignment change.
  const activeOrPausedForResolution = useMemo(
    () => (instances || []).find((i: any) => i?.status === 'active' || i?.status === 'paused') ?? null,
    [instances],
  );
  const effectiveWorkflowId = (activeOrPausedForResolution as any)?.workflow_id ?? workflowId;
  const workflowIdMismatch =
    !!workflowId && !!(activeOrPausedForResolution as any)?.workflow_id
      && workflowId !== (activeOrPausedForResolution as any).workflow_id;
  const { data: workflow } = useWorkflow(effectiveWorkflowId ?? null);
  const { data: steps = [] } = useWorkflowSteps(effectiveWorkflowId);
  const queryClient = useQueryClient();

  const isInstancePaused = (i: any) =>
    i?.status === 'paused' || (!!i?.paused_at && !i?.resumed_at);
  const activeInstance = instances.find(i => i.status === 'active' && !isInstancePaused(i));
  const pausedInstance = instances.find(i => isInstancePaused(i));
  // Terminal instance = workflow already finished (approved/rejected/cancelled).
  // We still render a read-only timeline for these instead of the misleading
  // "No active workflow instance found" empty state.
  const terminalInstance = instances.find(
    i => i.status === 'completed' || i.status === 'cancelled',
  );
  // If the applicant has already resubmitted, the entity status flips back to a
  // forward-moving state (e.g. pending_review/in_progress/submitted). In that
  // case the workflow must NOT render the "paused — awaiting applicant" UI,
  // even if the workflow_instances row is briefly still paused (legacy data /
  // race between resubmit and workflow resume).
  const RESUMED_STATUSES = new Set([
    'pending_review', 'in_progress', 'submitted', 'in_review', 'under_review',
  ]);
  const applicantHasResubmitted = !!applicationStatus && RESUMED_STATUSES.has(applicationStatus);
  const treatPausedAsActive = !activeInstance && !!pausedInstance && applicantHasResubmitted;
  const liveInstance = activeInstance || pausedInstance || terminalInstance;
  const isTerminal = !activeInstance && !pausedInstance && !!terminalInstance;
  const terminalKind = isTerminal ? (terminalInstance as any).status as 'completed' | 'cancelled' : null;

  // Resolve current step: prefer approval_steps.id match, then snapshot key (registrations).
  const currentStep = useMemo(() => {
    if (!liveInstance) return null;
    const byId = steps.find(s => s.id === (liveInstance as any).current_step_id);
    if (byId) return byId;
    const key = (liveInstance as any).current_step_key as string | undefined;
    if (key) {
      const byKey = steps.find(s => (s as any).local_id === key || s.id === key);
      if (byKey) return byKey;
    }
    return null;
  }, [liveInstance, steps]);
  const currentStepIdx = currentStep ? steps.findIndex(s => s.id === currentStep.id) : -1;
  const isLastLevel = currentStepIdx >= 0 && currentStepIdx === steps.length - 1;
  const isPaused = !activeInstance && !!pausedInstance && !treatPausedAsActive && !isTerminal;
  const livePauseSeconds = (liveInstance as any)?.total_pause_seconds ?? 0;
  const livePausedSince = isPaused ? ((liveInstance as any)?.paused_at ?? null) : null;


  // Skip per-step authorization checks for terminal instances — no actions are
  // possible on a completed/cancelled workflow.
  const { data: canActResult } = useCanActOnStep(
    user?.id,
    !isTerminal && (activeInstance || treatPausedAsActive) ? currentStep?.id : undefined,
  );
  const { data: configuredStepActions = [] } = useStepActions(currentStep?.id);
  const { data: dynamicRolesMap = {} } = useDynamicRolesMap();
  const workflowTitle = workflow?.name
    ? `${entityType === 'registration' ? 'Registration Workflow Review' : 'Workflow Review'} — ${workflow.name}`
    : (entityType === 'registration' ? 'Registration Workflow Review' : 'Workflow Review');

  const actorIds = useMemo(() => actions.map(a => a.actor_id).filter((x): x is string => !!x), [actions]);
  const { data: actorsMap = {} } = useActorsMap(actorIds);

  const actionsByStep = useMemo(() => {
    const map = new Map<string, ActionRecord[]>();
    actions.forEach(a => {
      if (!a.step_id) return;
      const arr = map.get(a.step_id) || [];
      arr.push(a);
      map.set(a.step_id, arr);
    });
    return map;
  }, [actions]);

  type StepStatus = 'completed' | 'current' | 'upcoming' | 'paused' | 'returned';
  const stepStatuses = useMemo<StepStatus[]>(() => {
    return steps.map((s, idx) => {
      const history = actionsByStep.get(s.id) || [];
      const decisive = [...history].reverse().find(a =>
        ['approve', 'reject', 'send_back', 'escalate', 'request_resubmission', 'return_for_correction', 'request_more_info'].includes(a.action_type),
      );
      // Terminal instance: every step that has a decisive action is completed
      // (or 'returned' if it was sent back). Steps without an action stay
      // upcoming. The instance's resolved current step is treated as the
      // outcome step and marked completed/returned based on its last action.
      if (isTerminal) {
        if (decisive) {
          return decisive.action_type === 'send_back' ? 'returned' : 'completed';
        }
        // A step at or before the outcome step was passed through, even when no
        // decisive action was recorded on it (e.g. only a saved comment).
        if (currentStepIdx >= 0 && idx <= currentStepIdx) {
          return terminalKind === 'cancelled' && idx === currentStepIdx ? 'returned' : 'completed';
        }
        if (currentStep && s.id === currentStep.id) {
          return terminalKind === 'cancelled' ? 'returned' : 'completed';
        }
        return 'upcoming';
      }

      if (currentStep && s.id === currentStep.id) {
        if (isPaused) return 'paused';
        return 'current';
      }
      if (decisive) {
        if (decisive.action_type === 'send_back') return 'returned';
        return 'completed';
      }
      if (currentStepIdx >= 0 && idx < currentStepIdx) return 'completed';
      return 'upcoming';
    });
  }, [steps, actionsByStep, currentStep, currentStepIdx, isPaused, isTerminal, terminalKind]);

  // Per-step SLA start time: step N starts at the prior step's decisive action,
  // step 0 starts at the workflow instance start. Returns null for upcoming steps
  // that have not begun yet.
  const stepStartedAt = useMemo<Array<string | null>>(() => {
    const decisiveSet = new Set([
      'approve', 'reject', 'send_back', 'escalate',
      'request_resubmission', 'return_for_correction', 'request_more_info',
    ]);
    const instanceStart = (liveInstance as any)?.started_at ?? (liveInstance as any)?.created_at ?? null;
    // Last time the instance advanced. Used as the fallback for step N so a
    // later step's clock is NEVER measured from the original submission time.
    const lastAdvanceAt = (liveInstance as any)?.updated_at ?? instanceStart;
    const firstStepStart = applicationSubmittedAt || applicationCreatedAt || instanceStart;
    return steps.map((s, idx) => {
      const status = stepStatuses[idx];
      if (status === 'upcoming') return null;
      if (idx === 0) return firstStepStart;
      // Most recent decisive action across ALL preceding steps.
      let latestPrior: string | null = null;
      for (let i = 0; i < idx; i += 1) {
        const history = actionsByStep.get(steps[i].id) || [];
        history.forEach((a) => {
          if (!decisiveSet.has(a.action_type) || !a.created_at) return;
          if (!latestPrior || new Date(a.created_at).getTime() > new Date(latestPrior).getTime()) {
            latestPrior = a.created_at;
          }
        });
      }
      return latestPrior ?? lastAdvanceAt;
    });
  }, [steps, stepStatuses, actionsByStep, liveInstance, applicationSubmittedAt, applicationCreatedAt]);

  // Collect approver user_ids across all steps (specific_users mode) so we can
  // resolve their display names without a query-per-step.
  const specificApproverIds = useMemo(() => {
    const ids = new Set<string>();
    steps.forEach((s: any) => {
      if (s?.approver_type === 'specific_users') {
        const cfg = (s.approver_config || {}) as { user_ids?: string[] };
        (cfg.user_ids || []).forEach(id => id && ids.add(id));
      }
    });
    return Array.from(ids);
  }, [steps]);

  const { data: approverNamesMap = {} } = useQuery({
    queryKey: ['workflow-specific-approvers', specificApproverIds.sort().join(',')],
    enabled: specificApproverIds.length > 0,
    queryFn: async () => {
      const { data } = await fetchProfileNames(specificApproverIds);
      const map: Record<string, string> = {};
      ((data as any[]) || []).forEach(p => {
        map[p.id] = p.full_name || p.email || p.id;
      });
      return map;
    },
    staleTime: 60_000,
  });

  const stepRoleLabel = (step: any): string => {
    if ((step?.approver_type ?? 'role_based_user') === 'specific_users') {
      const cfg = (step?.approver_config || {}) as { user_ids?: string[] };
      const ids = cfg.user_ids || [];
      if (ids.length === 0) return 'Specific users (none selected)';
      const names = ids.map(id => approverNamesMap[id] || 'User');
      const head = names.slice(0, 3).join(', ');
      const extra = names.length > 3 ? ` +${names.length - 3} more` : '';
      return `Specific user${ids.length > 1 ? 's' : ''}: ${head}${extra}`;
    }
    // A step may allow several roles; show them all rather than only the first.
    const cfgRoleIds = ((step?.approver_config || {}) as { role_ids?: string[] }).role_ids || [];
    const roleIds = Array.from(new Set([step?.approver_role_id, ...cfgRoleIds].filter(Boolean))) as string[];
    if (roleIds.length > 0) {
      const names = roleIds.map(id => dynamicRolesMap[id]).filter(Boolean) as string[];
      if (names.length === 0) return 'Configured role missing';
      const head = names.slice(0, 3).join(', ');
      const extra = names.length > 3 ? ` +${names.length - 3} more` : '';
      return `${head}${extra}`;
    }
    return `Legacy role: ${ROLE_LABELS[step?.approver_role as AppRole] || step?.approver_role}`;
  };

  // Header sub-label for a step: once a step has recorded activity we show WHO
  // acted on it (the configured role is often a broad allow-list such as
  // "Super Admin" and is misleading after the fact).
  const stepActorLabel = (step: any, status: string): string => {
    const list = actionsByStep.get(step.id) || [];
    if (list.length > 0 && (status === 'completed' || status === 'returned')) {
      const decisiveTypes = new Set(['approve', 'reject', 'send_back', 'escalate', 'request_resubmission', 'return_for_correction', 'request_more_info']);
      const chosen = [...list].reverse().find(a => decisiveTypes.has(a.action_type)) || list[list.length - 1];
      const actorName = chosen.actor_id ? (actorsMap[chosen.actor_id]?.name || 'Unknown user') : 'System';
      const verb = chosen.action_type === 'save_comment' || chosen.action_type === 'remark'
        ? 'Comment by'
        : `${actionLabel(chosen.action_type)} by`;
      return `${verb} ${actorName}`;
    }
    return `Assigned to ${stepRoleLabel(step)}`;
  };



  const focusStepId = currentStep?.id ?? steps[steps.length - 1]?.id;
  const [openStepId, setOpenStepId] = useState<string | undefined>(focusStepId);
  useEffect(() => {
    if (focusStepId) setOpenStepId(focusStepId);
  }, [focusStepId]);

  // Declared BEFORE any early return to preserve hook order (fixes React error #310).
  const pauseCauseAction = useMemo(() => {
    if (!isPaused) return null;
    const causes = new Set(['request_resubmission', 'return_for_correction', 'request_more_info']);
    return [...actions].reverse().find(a => causes.has(a.action_type)) || null;
  }, [actions, isPaused]);

  const [previewState, setPreviewState] = useState<{ actionType: WorkflowActionType; label: string; requireComments: boolean; requireSignature: boolean } | null>(null);

  // Dev-only diagnostic. MUST be declared before the early-returns below so
  // hook order stays stable across renders (otherwise React throws #310 and
  // the outer ErrorBoundary renders "Unable to load workflow details").
  useEffect(() => {
    if (!import.meta.env.DEV || !currentStep) return;
    const rows = (configuredStepActions as StepAction[]) || [];
    const localCanBy: Record<string, boolean> = {
      approve: (!!canActResult?.can_approve || !!canActResult?.can_forward) && !isPaused,
      reject: !!canActResult?.can_reject && !isPaused,
      send_back: !!canActResult?.can_send_back && !isPaused,
      escalate: !!canActResult?.can_escalate && !isPaused,
      request_resubmission: !!canActResult?.can_request_resubmission && !isPaused,
      return_for_correction: !!canActResult?.can_return_for_correction && !isPaused,
      request_more_info: !!canActResult?.can_request_more_info && !isPaused,
    };
    const configuredTypes = rows.map(r => `${r.action_type}${r.is_enabled ? '' : '(disabled)'}${r.label ? `[label="${r.label}"]` : ''}`);
    const hiddenReasons: Record<string, string> = {};
    rows.filter(r => r.is_enabled).forEach(r => {
      const type = r.action_type as string;
      if (localCanBy[type]) return;
      hiddenReasons[type] = !canActResult
        ? 'permissions-unknown'
        : !canActResult.can_act
          ? `not-authorized (reason=${canActResult.reason})`
          : `backend can_${type}=false (allowed_actions=${JSON.stringify(canActResult.allowed_actions)})`;
    });
     
    console.debug('[WorkflowPanel] action diagnostic', {
      stepId: currentStep.id,
      stepName: currentStep.name,
      configured: configuredTypes,
      backendAllowed: canActResult?.allowed_actions,
      canByType: localCanBy,
      hidden: hiddenReasons,
    });
  }, [currentStep, configuredStepActions, canActResult, isPaused]);

  // ─── Early-return guards (after ALL hooks above) ───
  if (!effectiveWorkflowId) {
    return (
      <Card><CardContent className="py-6 text-sm text-muted-foreground">
        No workflow is attached to this {entityNoun}.
      </CardContent></Card>
    );
  }
  if (audienceLoading) {
    return (
      <Card><CardContent className="py-6 text-sm text-muted-foreground" role="status">
        Loading review access…
      </CardContent></Card>
    );
  }
  if (!isInternal) {
    return (
      <Card><CardContent className="py-6 text-sm text-muted-foreground">
        You do not have permission to review this {entityNoun}.
      </CardContent></Card>
    );
  }
  // Never present "loading" or "failed to read" as "no workflow".
  if (instancesLoading) {
    return (
      <Card><CardContent className="py-6 flex items-center gap-2 text-sm text-muted-foreground">
        <Loader2 className="h-4 w-4 animate-spin" /> Loading workflow…
      </CardContent></Card>
    );
  }
  if (instancesError) {
    return (
      <Card><CardContent className="py-6 space-y-3 text-sm">
        <p className="font-medium text-destructive">Unable to load workflow</p>
        <p className="text-xs text-muted-foreground">
          {(instancesError as any)?.message || 'The workflow could not be read.'}
        </p>
        <Button variant="outline" size="sm" onClick={() => refetchInstances()}>Retry</Button>
      </CardContent></Card>
    );
  }
  if (!liveInstance) {

    if (instances.length === 0 && ['submitted', 'in_progress', 'pending', 'pending_review', 'under_review', 'in_review'].includes(applicationStatus)) {
      return (
        <Card><CardContent className="py-6 text-sm text-muted-foreground">
          Workflow has not started yet. It will be created automatically when the {entityNoun} is submitted.
        </CardContent></Card>
      );
    }
    return (
      <Card><CardContent className="py-6 text-sm text-muted-foreground">
        No active workflow instance found for this {entityNoun}.
      </CardContent></Card>
    );
  }
  // Approval result — shows no account detail, password or setup link. Declared before the
  // early returns: a final approval makes the workflow terminal at once, and the result must
  // still be shown on that (terminal) view.
  const approvalResultDialog = (
      <Dialog open={!!approvalResult} onOpenChange={() => setApprovalResult(null)}>
        <DialogContent className="max-w-md">
          <DialogHeader>
            <DialogTitle className="flex items-center gap-2">
              <CheckCircle className="h-5 w-5 text-green-600" />
              {approvalResult?.post_license ? 'Request Approved' : 'Application Approved'}
            </DialogTitle>
            <DialogDescription>
              {approvalResult?.post_license
                ? 'The licence record has been updated.'
                : 'The license has been generated.'}
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-4 pt-2">
            {approvalResult?.license_number && (
              <div className="flex items-center justify-between p-3 bg-muted rounded-lg">
                <div>
                  <p className="text-xs text-muted-foreground">License Number</p>
                  <p className="font-mono font-bold text-lg">{approvalResult.license_number}</p>
                </div>
                <Button
                  variant="ghost"
                  size="sm"
                  onClick={() => safeCopy(approvalResult.license_number!, 'License number copied')}
                >
                  <Copy className="h-4 w-4" />
                </Button>
              </div>
            )}

            {/* Licence issue never creates a portal user: staff create the Primary User. */}
            {approvalResult?.primary_user_required && (
              <div className="flex items-start gap-2 rounded-md border border-warning/40 bg-warning/5 p-3 text-sm" data-testid="approval-primary-user-required">
                <AlertTriangle className="h-4 w-4 text-warning mt-0.5 shrink-0" />
                <div className="space-y-2">
                  <p className="font-medium">Primary User not yet created</p>
                  <p className="text-xs text-muted-foreground">{PRIMARY_USER_REQUIRED_TEXT}</p>
                  {approvalResult.licensee_id && (
                    <Button asChild variant="outline" size="sm">
                      <Link to={webUsersTabPath(approvalResult.licensee_id)}>Open Web Users</Link>
                    </Button>
                  )}
                </div>
              </div>
            )}

            {approvalResult?.provisioning_warning && (
              <div className="flex items-start gap-2 rounded-md border border-warning/40 bg-warning/5 p-3 text-sm">
                <AlertTriangle className="h-4 w-4 text-warning mt-0.5 shrink-0" />
                <div>
                  <p className="font-medium text-warning">Licence setup needs attention</p>
                  <p className="text-xs text-muted-foreground mt-1">{approvalResult.provisioning_warning}</p>
                </div>
              </div>
            )}
          </div>
        </DialogContent>
      </Dialog>
  );

  // Terminal (completed/cancelled) instance → render a read-only timeline.
  // No action UI, no live SLA timers. Bypasses the currentStep guard below
  // because terminal workflows must still display their history even when the
  // recorded current_step_id is no longer in the current workflow version.
  if (isTerminal) {
    const terminalAt = (liveInstance as any).completed_at
      ?? (liveInstance as any).updated_at
      ?? (liveInstance as any).ended_at
      ?? null;
    const terminalAtLabel = terminalAt ? formatDateTime(terminalAt) : null;
    return (
      <>
      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="text-base flex items-center gap-2">
            <Shield className="h-4 w-4 text-primary" />
            {workflowTitle} — Level {steps.length} of {steps.length}
            <Badge
              variant="outline"
              className={cn(
                'ml-2 text-[10px]',
                terminalKind === 'cancelled' ? 'border-muted-foreground text-muted-foreground' : 'border-success text-success',
              )}
            >
              {terminalKind === 'cancelled' ? 'Cancelled' : 'Completed'}
            </Badge>
          </CardTitle>
        </CardHeader>
        <CardContent className="space-y-4">
          <div
            className={cn(
              'rounded-md border p-3 text-sm space-y-1',
              terminalKind === 'cancelled'
                ? 'border-muted bg-muted/40'
                : 'border-success/40 bg-success/5',
            )}
          >
            <div
              className={cn(
                'flex items-center gap-2 font-medium',
                terminalKind === 'cancelled' ? 'text-muted-foreground' : 'text-success',
              )}
            >
              <CheckCircle className="h-4 w-4" />
              {terminalKind === 'cancelled'
                ? 'Workflow cancelled'
                : `Workflow completed${terminalAtLabel ? ` on ${terminalAtLabel}` : ''}`}
            </div>
            {terminalKind !== 'cancelled' && (
              <p className="text-xs text-muted-foreground">
                Final outcome: <strong className="capitalize">{applicationStatus.replace(/_/g, ' ')}</strong>
                {terminalAtLabel && terminalKind !== 'completed' ? null : null}
              </p>
            )}
          </div>

          <Accordion
            type="single"
            collapsible
            value={openStepId}
            onValueChange={(v) => setOpenStepId(v || undefined)}
            className="w-full divide-y rounded-md border border-border/60"
          >
            {steps.map((s, idx) => {
              const status = stepStatuses[idx];
              const isDone = status === 'completed' || status === 'returned';
              const StatusIcon = isDone ? CheckCircle : Circle;
              return (
                <AccordionItem key={s.id} value={s.id} className="border-0 px-3">
                  <AccordionTrigger className="hover:no-underline py-3">
                    <div className="flex flex-1 items-center gap-3 pr-3 text-left">
                      <StatusIcon
                        className={cn(
                          'h-4 w-4 shrink-0',
                          isDone ? 'text-success' : 'text-muted-foreground/50',
                        )}
                      />
                      <div className="min-w-0 flex-1">
                        <p className="text-sm truncate font-medium">{s.name}</p>
                        <p className="text-xs text-muted-foreground truncate">Step {idx + 1} · {stepActorLabel(s, status)}</p>

                      </div>
                      <div className="flex items-center gap-2 shrink-0">
                        {s.sla_hours ? (
                          <span className="hidden sm:inline-flex items-center gap-1 text-[10px] text-muted-foreground">
                            <Clock className="h-3 w-3" />
                            {s.sla_hours}h
                          </span>
                        ) : null}
                        {status === 'completed' && <Badge variant="approved" className="text-[10px]">Completed</Badge>}
                        {status === 'returned' && <Badge variant="outline" className="text-[10px] border-warning text-warning">Sent Back</Badge>}
                        {status === 'upcoming' && <Badge variant="outline" className="text-[10px]">Not reached</Badge>}
                      </div>
                    </div>
                  </AccordionTrigger>
                  <AccordionContent className="pb-4">
                    {isDone ? (
                      (() => {
                        const list = actionsByStep.get(s.id) || [];
                        if (list.length === 0) {
                          return <p className="text-xs text-muted-foreground">No recorded actions for this step.</p>;
                        }
                        return (
                          <div className="space-y-2">
                            {list.map(a => {
                              const actor = a.actor_id ? actorsMap[a.actor_id] : null;
                              return (
                                <div key={a.id} className="rounded-md border border-border/60 bg-muted/30 p-2 text-xs space-y-1">
                                  <div className="flex items-center justify-between gap-2 flex-wrap">
                                    <span className="font-medium">{actionLabel(a.action_type)}</span>
                                    <span className="text-muted-foreground">{formatDateTime(a.created_at)}</span>
                                  </div>
                                  <div className="flex items-center gap-1 text-muted-foreground">
                                    <UserIcon className="h-3 w-3" />
                                    <span>{actor?.name || (a.actor_id ? 'Unknown user' : 'System')}</span>
                                    {actor?.email && <span className="text-muted-foreground/70">· {actor.email}</span>}
                                  </div>
                                  {a.comments && (
                                    <p className="whitespace-pre-wrap text-foreground/80 border-l-2 border-border pl-2">{a.comments}</p>
                                  )}
                                  {a.signature_data_url && (
                                    <div className="pt-1">
                                      <p className="text-[10px] uppercase tracking-wide text-muted-foreground mb-1">Signature</p>
                                      <img
                                        src={a.signature_data_url}
                                        alt="Digital signature"
                                        className="h-12 rounded border border-border bg-white object-contain"
                                      />
                                    </div>
                                  )}
                                </div>
                              );
                            })}
                          </div>
                        );

                      })()
                    ) : (
                      <p className="text-xs text-muted-foreground">
                        This step was never reached because the workflow ended earlier.
                      </p>
                    )}
                  </AccordionContent>

                </AccordionItem>
              );
            })}
          </Accordion>
        </CardContent>
      </Card>
      {approvalResultDialog}
      </>
    );
  }
  if (!currentStep) {
    return (
      <Card><CardContent className="py-6 text-sm">
        <div className="flex items-start gap-2">
          <AlertTriangle className="h-4 w-4 text-warning mt-0.5 shrink-0" />
          <div>
            <p className="font-medium">Current workflow step could not be resolved</p>
            <p className="text-xs text-muted-foreground mt-1">
              The workflow instance references a step that is not present in the current workflow version.
              Please check the workflow configuration.
            </p>
          </div>
        </div>
      </CardContent></Card>
    );
  }

  // Per-action permissions (backend authoritative). The granular flags
  // (can_approve, can_reject, …) are consumed inside the dynamic button
  // builder below via `canByType` — they are not pulled out as standalone
  // locals to avoid drift.
  const canAddRemark = !!canActResult?.can_add_remark && entityType === 'application';
  const permissionsUnknown = activeInstance && canActResult === null;


  const executeAction = async (
    actionType: WorkflowActionType,
    overrides: ActionNotificationOverride[] = [],
    signatureDataUrl: string | null = null,
  ) => {
    if (!user || !liveInstance || !currentStep) return;
    setProcessingAction(actionType);
    try {
      const fnName = entityType === 'registration' ? 'perform-registration-workflow-action' : 'perform-workflow-action';
      const body: Record<string, unknown> = entityType === 'registration'
        ? {
            registration_id: applicationId,
            instance_id: liveInstance.id,
            step_id: currentStep.id,
            action_type: actionType,
            comments: comment,
            notification_overrides: overrides,
            signature_data_url: signatureDataUrl,
          }
        : {
            application_id: applicationId,
            instance_id: liveInstance.id,
            step_id: currentStep.id,
            action_type: actionType,
            comments: comment,
            notification_overrides: overrides,
            signature_data_url: signatureDataUrl,
          };
      const { data, error } = await supabase.functions.invoke(fnName, { body });

      if (error) {
        // Connection dropped / timed out: the server may still have completed
        // the action. Re-check instead of showing a raw network error.
        if ((error as any)?.name === 'FunctionsFetchError' || (error as any)?.name === 'FunctionsRelayError') {
          queryClient.invalidateQueries({ queryKey: ['workflow_instances'] });
          queryClient.invalidateQueries({ queryKey: ['approval_actions'] });
          queryClient.invalidateQueries({ queryKey: entityType === 'registration' ? ['registrations'] : ['applications'] });
          onStatusChange?.();
          toast.warning(
            'The connection was interrupted before the server replied. The page has been refreshed — check the status. If it has not changed, please try again.',
            { duration: 12000 },
          );
          return;
        }
        let serverPayload: any = null;
        try {
          const ctx = (error as any).context;
          if (ctx && typeof ctx.json === 'function') serverPayload = await ctx.json();
        } catch { /* ignore */ }
        toast.error(describeWorkflowActionFailure(serverPayload, error.message), { duration: 12000 });
        return;
      }
      if (data?.error) {
        toast.error(describeWorkflowActionFailure(data, data.error), { duration: 12000 });
        return;
      }

      if (entityType === 'application' && actionType === 'escalate') {
        const { error: rpcError } = await supabase.rpc('escalate_application', {
          _application_id: applicationId,
          _reason: comment,
        });
        if (rpcError) {
          toast.error(rpcError.message || 'Escalation gate failed');
          return;
        }
      }



      if (entityType === 'application' && actionType === 'approve' && isLastLevel) {
        setApprovalResult({
          license_number: data.license_number,
          primary_user_required: data.primary_user_required === true,
          licensee_id: data.licensee_id ?? null,
          provisioning_warning: data.provisioning_warning ?? null,
          post_license: data.post_license === true,
        });
        toast.success(data.message || `Application approved! License: ${data.license_number || ''}`.trim());
      } else {
        toast.success(data?.message || actionSuccessMessage(actionType, isLastLevel, entityNoun));
      }
      setComment('');
      setPreviewState(null);
      queryClient.invalidateQueries({ queryKey: ['workflow_instances'] });
      queryClient.invalidateQueries({ queryKey: ['approval_actions'] });
      queryClient.invalidateQueries({ queryKey: ['application-licensing-readiness'] });
      queryClient.invalidateQueries({ queryKey: ['user_can_act_on_workflow_step'] });
      queryClient.invalidateQueries({ queryKey: entityType === 'registration' ? ['registrations'] : ['applications'] });
      onStatusChange?.();
    } catch (err: any) {
      toast.error(err?.message || 'Action failed');
    } finally {
      setProcessingAction(null);
    }
  };

  const handleAction = (actionType: WorkflowActionType, requireCommentsOverride?: boolean) => {
    if (!user || !liveInstance || !currentStep) return;
    const requiresRemarks = requireCommentsOverride ?? isRemarksRequired(actionType);
    if (requiresRemarks && !comment.trim()) {
      toast.error(remarksRequiredMessage(actionType, entityNoun));
      return;
    }
    // Open preview dialog so the reviewer can inspect / edit the notification
    // email(s) before the action is committed. Empty bindings → dialog still
    // confirms but shows "no email configured".
    const def = actionButtonsList.find(a => a.type === actionType);
    const cfgRow = (configuredStepActions as StepAction[]).find(
      a => a.action_type === actionType && a.is_enabled,
    );
    setPreviewState({
      actionType,
      label: def?.label ?? actionType,
      requireComments: requiresRemarks,
      // Signature capture is hidden from workflow actions (config untouched).
      requireSignature: WORKFLOW_SIGNATURE_CAPTURE_ENABLED
        && (!!cfgRow?.require_digital_signature || !!(currentStep as any)?.require_digital_signature),
    });
  };


  const handleAddRemark = async () => {
    if (!user || !liveInstance || !currentStep) return;
    const trimmed = comment.trim();
    if (!trimmed) { toast.error('Please enter a remark.'); return; }
    setProcessingAction('__remark__');
    try {
      const { data, error } = await supabase.functions.invoke('add-application-remark', {
        body: { application_id: applicationId, instance_id: liveInstance.id, step_id: currentStep.id, comments: trimmed },
      });
      if (error) {
        let msg = error.message || 'Failed to add remark';
        try {
          const ctx = (error as any).context;
          if (ctx && typeof ctx.json === 'function') {
            const body = await ctx.json();
            if (body?.error) msg = body.error;
          }
        } catch { /* ignore */ }
        toast.error(msg);
        return;
      }
      if ((data as any)?.error) { toast.error((data as any).error); return; }
      toast.success('Remark added');
      setComment('');
      queryClient.invalidateQueries({ queryKey: ['approval_actions'] });
      onStatusChange?.();
    } catch (e: any) {
      toast.error(e?.message || 'Failed to add remark');
    } finally {
      setProcessingAction(null);
    }
  };

  // ─── Build action buttons from configured `approval_step_actions` rows
  //     (enabled only), intersected with backend per-action permissions.
  //     Falls back to legacy hardcoded buttons only when NO config rows exist.
  type ActionDef = {
    type: WorkflowActionType;
    label: string;
    icon: React.ReactNode;
    variant: 'default' | 'destructive' | 'outline';
    requireComments: boolean;
  };

  // Fallback labels mirror action_type 1:1. We NEVER silently rename "approve"
  // to "Forward to Next Level" — if admins want a custom label they must set
  // approval_step_actions.label explicitly.
  const fallbackLabel = (type: WorkflowActionType): string => {
    switch (type) {
      case 'approve': return 'Approve';
      case 'reject': return 'Reject';
      case 'send_back': return 'Send Back';
      case 'escalate': return 'Escalate';
      case 'request_resubmission': return 'Request Resubmission';
      case 'return_for_correction': return 'Return for Correction';
      case 'request_more_info': return 'Request More Information';
      case 'save_comment': return 'Add Comment';
      default: return humanizeActionKey(type);
    }
  };
  const iconFor = (type: WorkflowActionType): React.ReactNode => {
    switch (type) {
      case 'approve': return <CheckCircle className="h-4 w-4 mr-1" />;
      case 'reject': return <XCircle className="h-4 w-4 mr-1" />;
      case 'send_back': return <ArrowDown className="h-4 w-4 mr-1" />;
      case 'escalate': return <ArrowUp className="h-4 w-4 mr-1" />;
      default: return <ArrowRight className="h-4 w-4 mr-1" />;
    }
  };
  const variantFor = (type: WorkflowActionType): 'default' | 'destructive' | 'outline' =>
    type === 'reject' ? 'destructive' : type === 'approve' ? 'default' : 'outline';

  const canByType: Record<WorkflowActionType, boolean> = {
    approve: (!!canActResult?.can_approve || !!canActResult?.can_forward) && !isPaused,
    reject: !!canActResult?.can_reject && !isPaused,
    send_back: !!canActResult?.can_send_back && !isPaused,
    escalate: !!canActResult?.can_escalate && !isPaused,
    request_resubmission: !!canActResult?.can_request_resubmission && !isPaused,
    return_for_correction: !!canActResult?.can_return_for_correction && !isPaused,
    request_more_info: !!canActResult?.can_request_more_info && !isPaused,
    save_comment: !!canActResult?.can_add_remark && !isPaused,
  };

  const enabledConfigured = (configuredStepActions as StepAction[])
    .filter(a => a.is_enabled)
    .slice()
    .sort((a, b) => (a.sort_order - b.sort_order) || a.action_type.localeCompare(b.action_type));

  const actionButtonsList: ActionDef[] = [];
  // Strict config-driven rendering. Buttons are ONLY rendered when there is an
  // enabled row in `approval_step_actions` for the current step. No static /
  // legacy fallback — if nothing is configured, the panel shows
  // "No actions are configured for this step." (see render below).
  {
    const seen = new Set<WorkflowActionType>();
    for (const row of enabledConfigured) {
      const type = row.action_type as WorkflowActionType;
      if (seen.has(type)) continue;
      seen.add(type);
      if (!canByType[type]) continue;
      actionButtonsList.push({
        type,
        label: row.label?.trim() || fallbackLabel(type),
        icon: iconFor(type),
        variant: variantFor(type),
        requireComments: !!row.require_comments,
      });
    }
  }



  const noWorkflowActions = actionButtonsList.length === 0;
  const noConfiguredActions = enabledConfigured.length === 0;
  const stepHasNoAllowedActions = hasNoAllowedActions(canActResult?.allowed_actions ?? (currentStep as any).allowed_actions);
  const anyRemarksRequired = actionButtonsList.some(a => a.requireComments);
  const remarksRequiredLabels = actionButtonsList.filter(a => a.requireComments).map(a => a.label);


  // (Diagnostic useEffect was hoisted above the early-returns to keep hook order stable.)



  const remarksBlock = !isPaused && (canAddRemark || !noWorkflowActions) && (
    <div className="space-y-2">
      <Label className="text-sm">
        Remarks / Comments
        {anyRemarksRequired && <span className="text-destructive ml-1">*</span>}
      </Label>
      <Textarea
        value={comment}
        onChange={e => setComment(e.target.value)}
        placeholder={
          anyRemarksRequired
            ? `Required for: ${remarksRequiredLabels.join(', ')}.`
            : 'Record an observation, query, or note for the assigned approver…'
        }
        rows={3}
        disabled={processing}
      />
      {noWorkflowActions && canAddRemark && (
        <p className="text-xs text-muted-foreground">
          {pendingStepMessage(currentStep as any, {
            dynamicRolesMap,
            userNamesMap: approverNamesMap,
            legacyRoleLabels: ROLE_LABELS as Record<string, string>,
          }).text}{' '}
          You can add a remark for the audit trail.
        </p>
      )}

    </div>
  );

  const actionButtons = !isPaused && (
    <div className="flex gap-2 flex-wrap">
      {actionButtonsList.map(a => {
        const isThisProcessing = processingAction === a.type;
        const requiresRemarks = a.requireComments;
        return (
          <Button
            key={a.label}
            variant={a.variant}
            size="sm"
            onClick={() => handleAction(a.type, a.requireComments)}
            disabled={processing}
            title={requiresRemarks ? 'Remarks required' : undefined}
          >
            {isThisProcessing ? <Loader2 className="h-4 w-4 mr-1 animate-spin" /> : a.icon}
            {a.label}
            {requiresRemarks && (
              <span className="ml-2 inline-flex items-center rounded-sm bg-background/20 px-1 text-[10px] font-medium">
                Remarks required
              </span>
            )}
          </Button>
        );
      })}
      {canAddRemark && noWorkflowActions && (
        <Button data-rbac="application_management.create"
          variant="outline"
          size="sm"
          onClick={handleAddRemark}
          disabled={processing || !comment.trim()}
        >
          {processingAction === '__remark__' ? <Loader2 className="h-4 w-4 mr-1 animate-spin" /> : <MessageSquare className="h-4 w-4 mr-1" />}
          Add Remark
        </Button>
      )}
    </div>
  );

  const renderStepHistory = (stepId: string) => {
    const list = actionsByStep.get(stepId) || [];
    if (list.length === 0) {
      return <p className="text-xs text-muted-foreground">No recorded actions for this step yet.</p>;
    }
    return (
      <div className="space-y-2">
        {list.map(a => {
          const actor = a.actor_id ? actorsMap[a.actor_id] : null;
          return (
            <div key={a.id} className="rounded-md border border-border/60 bg-muted/30 p-2 text-xs space-y-1">
              <div className="flex items-center justify-between gap-2 flex-wrap">
                <span className="font-medium">{actionLabel(a.action_type)}</span>
                <span className="text-muted-foreground">{formatDateTime(a.created_at)}</span>
              </div>
              <div className="flex items-center gap-1 text-muted-foreground">
                <UserIcon className="h-3 w-3" />
                <span>{actor?.name || (a.actor_id ? 'Unknown user' : 'System')}</span>
                {actor?.email && <span className="text-muted-foreground/70">· {actor.email}</span>}
              </div>
              {a.comments && (
                <p className="whitespace-pre-wrap text-foreground/80 border-l-2 border-border pl-2">{a.comments}</p>
              )}
              {a.signature_data_url && (
                <div className="pt-1">
                  <p className="text-[10px] uppercase tracking-wide text-muted-foreground mb-1">Signature</p>
                  <img
                    src={a.signature_data_url}
                    alt="Digital signature"
                    className="h-12 rounded border border-border bg-white object-contain"
                  />
                </div>
              )}

            </div>
          );
        })}
      </div>
    );
  };

  // pauseCauseAction is computed above (hoisted before early returns)


  const renderStatusBadge = (status: StepStatus) => {
    switch (status) {
      case 'completed': return <Badge variant="approved" className="text-[10px]">Completed</Badge>;
      case 'current':   return <Badge variant="pending" className="text-[10px]">Pending Action</Badge>;
      case 'paused':    return <Badge variant="outline" className="text-[10px] border-warning text-warning">Awaiting Applicant</Badge>;
      case 'returned':  return <Badge variant="outline" className="text-[10px] border-warning text-warning">Sent Back</Badge>;
      default:          return <Badge variant="outline" className="text-[10px]">Upcoming</Badge>;
    }
  };

  return (
    <Card>
      <CardHeader className="pb-3">
        <CardTitle className="text-base flex items-center gap-2">
          <Shield className="h-4 w-4 text-primary" />
          {workflowTitle} — Level {Math.max(currentStepIdx, 0) + 1} of {steps.length}
          {isPaused && (
            <Badge variant="outline" className="ml-2 border-warning text-warning text-[10px]">
              <PauseCircle className="h-3 w-3 mr-1" /> Paused
            </Badge>
          )}
        </CardTitle>
      </CardHeader>
      <CardContent className="space-y-4">
        {workflowIdMismatch && isInternal && (
          <div className="rounded-md border border-warning/40 bg-warning/5 px-3 py-2 text-xs text-warning-foreground">
            This {entityNoun} is linked to a different workflow than its active
            instance. Showing the instance workflow ({steps.length} step{steps.length === 1 ? '' : 's'}).
          </div>
        )}
        {isInternal && (
          <div className="rounded-md border border-border/60 bg-muted/30 px-3 py-2 text-xs text-muted-foreground">
            <div className="font-medium text-foreground">Workflow diagnostics</div>
            <div className="mt-1 grid gap-1 sm:grid-cols-2">
              <span>Workflow: {workflow?.name || 'Unknown'}</span>
              <span>Steps loaded: {steps.length}</span>
              <span>Entity type: {(liveInstance as any)?.entity_type || entityType}</span>

              <span>Current step: {currentStep?.name || (liveInstance as any)?.current_step_id || 'none'}</span>
            </div>
          </div>
        )}
        {isPaused && (
          <div className="rounded-md border border-warning/40 bg-warning/5 p-3 text-sm space-y-2">
            <div className="flex items-center gap-2 font-medium text-warning">
              <PauseCircle className="h-4 w-4" />
              Workflow paused — awaiting applicant
            </div>
            {pauseCauseAction ? (
              <div className="text-xs text-muted-foreground space-y-1">
                <p>
                  Last action: <strong>{actionLabel(pauseCauseAction.action_type)}</strong>
                  {' · '}
                  {formatDateTime(pauseCauseAction.created_at)}
                  {pauseCauseAction.actor_id && actorsMap[pauseCauseAction.actor_id] && (
                    <> · by {actorsMap[pauseCauseAction.actor_id].name}</>
                  )}
                </p>
                {pauseCauseAction.comments && (
                  <p className="whitespace-pre-wrap border-l-2 border-warning/40 pl-2">{pauseCauseAction.comments}</p>
                )}
              </div>
            ) : (
              <p className="text-xs text-muted-foreground">The workflow will resume once the applicant resubmits.</p>
            )}
          </div>
        )}

        {permissionsUnknown && (
          <div className="flex items-start gap-2 rounded-md border border-warning/40 bg-warning/5 p-3 text-sm">
            <AlertTriangle className="h-4 w-4 text-warning mt-0.5 shrink-0" />
            <p className="text-xs">
              Unable to verify your workflow permissions. Please refresh or contact an administrator.
            </p>
          </div>
        )}

        <Accordion
          type="single"
          collapsible
          value={openStepId}
          onValueChange={(v) => setOpenStepId(v || undefined)}
          className="w-full divide-y rounded-md border border-border/60"
        >
          {steps.map((s, idx) => {
            const status = stepStatuses[idx];
            const isCurrent = status === 'current' || status === 'paused';
            const isDone = status === 'completed' || status === 'returned';
            const StatusIcon = isDone ? CheckCircle : isCurrent ? CircleDot : Circle;
            return (
              <AccordionItem
                key={s.id}
                value={s.id}
                className={cn('border-0 px-3', isCurrent && 'bg-primary/5')}
              >
                <AccordionTrigger className="hover:no-underline py-3">
                  <div className="flex flex-1 items-center gap-3 pr-3 text-left">
                    <StatusIcon
                      className={cn(
                        'h-4 w-4 shrink-0',
                        isDone && 'text-success',
                        isCurrent && 'text-primary',
                        !isDone && !isCurrent && 'text-muted-foreground/50',
                      )}
                    />
                    <div className="min-w-0 flex-1">
                      <p className={cn('text-sm truncate', isCurrent ? 'font-semibold' : 'font-medium')}>
                        {s.name}
                      </p>
                      <p className="text-xs text-muted-foreground truncate">Step {idx + 1} · {stepActorLabel(s, status)}</p>
                    </div>
                    <div className="flex items-center gap-2 shrink-0">
                      {s.sla_hours ? (
                        <span className="hidden sm:inline-flex items-center gap-1 text-[10px] text-muted-foreground">
                          <Clock className="h-3 w-3" />
                          {s.sla_hours}h
                        </span>
                      ) : null}
                      {WORKFLOW_SIGNATURE_CAPTURE_ENABLED && (s as any).require_digital_signature && (
                        <Badge variant="outline" className="text-[10px]" title="Approvers on this step must sign">
                          Signature required
                        </Badge>
                      )}
                      {(status === 'current' || status === 'paused') && s.sla_hours ? (
                        <StepSlaBadge
                          startedAt={stepStartedAt[idx]}
                          slaHours={s.sla_hours}
                          warningPct={s.sla_warning_threshold_percent}
                          escalationAfterHours={s.escalation_after_hours}
                          paused={status === 'paused'}
                          pauseSeconds={livePauseSeconds}
                          pausedSince={status === 'paused' ? livePausedSince : null}
                        />
                      ) : null}
                      {renderStatusBadge(status)}
                    </div>
                  </div>
                </AccordionTrigger>
                <AccordionContent className="pb-4">
                  {isCurrent && !isPaused ? (
                    <div className="space-y-4">
                      <div className="flex items-center justify-between">
                        <span className="text-sm font-medium">{s.name}</span>
                        <Badge variant="outline" className="text-xs">
                          Pending: {stepRoleLabel(s)}
                        </Badge>
                      </div>
                      {s.sla_hours && (
                        <SlaProgressPanel
                          input={{
                            startedAt: stepStartedAt[idx],
                            slaHours: s.sla_hours,
                            warningThresholdPercent: s.sla_warning_threshold_percent,
                            escalationAfterHours: s.escalation_after_hours,
                            paused: false,
                            pauseSeconds: livePauseSeconds,
                          }}
                          title={`SLA · ${s.name}`}
                        />
                      )}



                      {(actionsByStep.get(s.id)?.length ?? 0) > 0 && (
                        <>
                          <Separator />
                          <div>
                            <p className="text-xs font-medium text-muted-foreground mb-2">Activity on this step</p>
                            {renderStepHistory(s.id)}
                          </div>
                        </>
                      )}

                      <Separator />

                      {noConfiguredActions && (
                        <div className="flex items-start gap-2 rounded-md border border-destructive/40 bg-destructive/5 p-3 text-sm">
                          <AlertTriangle className="h-4 w-4 text-destructive mt-0.5 shrink-0" />
                          <div className="space-y-1">
                            <p className="font-medium text-destructive">No actions are configured for this step.</p>
                            <p className="text-xs text-muted-foreground">
                              Ask an administrator to enable at least one action under <em>Edit Steps → Step Actions</em>.
                            </p>
                          </div>
                        </div>
                      )}

                      {!noConfiguredActions && canActResult && !canActResult.can_act && (
                        <div className="flex items-start gap-2 rounded-md border border-primary/30 bg-primary/5 p-3 text-sm">
                          <Clock className="h-4 w-4 text-primary mt-0.5 shrink-0" />
                          <div className="space-y-1">
                            <p className="font-medium">Pending Review</p>
                            <p className="text-xs text-muted-foreground">
                              {pendingStepMessage(s as any, {
                                dynamicRolesMap,
                                userNamesMap: approverNamesMap,
                                legacyRoleLabels: ROLE_LABELS as Record<string, string>,
                              }).text}
                            </p>
                          </div>
                        </div>
                      )}



                      {WORKFLOW_SIGNATURE_CAPTURE_ENABLED && (s as any).require_digital_signature && (
                        <div className="flex items-start gap-2 rounded-md border border-primary/30 bg-primary/5 p-2 text-xs">
                          <Shield className="h-3.5 w-3.5 text-primary mt-0.5 shrink-0" />
                          <span>This step requires a digital signature. You'll be prompted to sign when you submit an action.</span>
                        </div>
                      )}

                      {remarksBlock}
                      {actionButtons}
                    </div>
                  ) : isCurrent && isPaused ? (
                    <div className="space-y-3">
                      <p className="text-xs text-muted-foreground">
                        This step is paused while the applicant responds. Approval actions are disabled until the applicant resubmits.
                      </p>
                      {renderStepHistory(s.id)}
                    </div>
                  ) : isDone ? (
                    renderStepHistory(s.id)
                  ) : (
                    <p className="text-xs text-muted-foreground">
                      This step is upcoming. It will become actionable once previous steps are completed.
                    </p>
                  )}
                </AccordionContent>
              </AccordionItem>
            );
          })}
        </Accordion>
      </CardContent>

      {approvalResultDialog}

      {isInternal && (
        <div className="mt-4">
          <SlaStageTimeline entityType={entityType} entityId={applicationId} />
        </div>
      )}

      {isInternal && entityType === 'application' && steps.some(s => s.is_legal_compliance_stage) && (

        <LegalNotesMount
          applicationId={applicationId}
          workflowInstanceId={liveInstance?.id ?? null}
          currentStepId={currentStep?.id ?? null}
          currentStepIsLegal={!!currentStep?.is_legal_compliance_stage}
          workflowHasLegalStep={steps.some(s => s.is_legal_compliance_stage)}
        />
      )}


      {/* Email preview & edit dialog — shown before any workflow action runs. */}
      {previewState && currentStep && (
        <WorkflowActionPreviewDialog
          open={!!previewState}
          onOpenChange={(v) => { if (!v) setPreviewState(null); }}
          stepId={currentStep.id}
          actionType={previewState.actionType}
          actionLabel={previewState.label}
          comments={comment}
          entityType={entityType}
          entityId={applicationId}
          actorName={user?.email || null}
          processing={processing}
          requireSignature={previewState.requireSignature}
          onConfirm={(overrides, signatureDataUrl) => executeAction(previewState.actionType, overrides, signatureDataUrl ?? null)}
        />
      )}
    </Card>
  );
}

interface LegalNotesMountProps {
  applicationId: string;
  workflowInstanceId: string | null;
  currentStepId: string | null;
  currentStepIsLegal: boolean;
  workflowHasLegalStep: boolean;
}

function LegalNotesMount(props: LegalNotesMountProps) {
  const { data: isLegalReviewer = false } = useIsLegalComplianceUser();
  const { user } = useAuth();
  const { hasPermission } = useUserDynamicPermissions();
  // Case owners/reviewers with workflow rights may raise and close referrals;
  // the RLS policies remain the authority on both reads and writes.
  const canRefer =
    hasPermission('application_management', 'workflow_action')
    || hasPermission('application_management', 'edit');

  return (
    <div className="mt-4 space-y-4">
      <LegalReferralPanel
        applicationId={props.applicationId}
        workflowInstanceId={props.workflowInstanceId}
        currentStepId={props.currentStepId}
        canRefer={canRefer}
        isLegalReviewer={isLegalReviewer}
        currentUserId={user?.id ?? null}
      />
      <LegalComplianceNotesSection
        {...props}
        isLegalReviewer={isLegalReviewer}
      />
    </div>
  );
}



