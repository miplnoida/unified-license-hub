import { escapeHtml } from '@/lib/licensing/decisionDocuments';
import { useState, useMemo, useEffect } from 'react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Checkbox } from '@/components/ui/checkbox';
import {
  Card, CardContent, CardHeader, CardTitle, CardDescription,
} from '@/components/ui/card';
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select';
import {
  Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription, DialogFooter,
} from '@/components/ui/dialog';
import {
  Collapsible, CollapsibleContent, CollapsibleTrigger,
} from '@/components/ui/collapsible';
import {
  Accordion, AccordionItem, AccordionTrigger, AccordionContent,
} from '@/components/ui/accordion';
import {
  GitBranch, Plus, Trash2, CheckCircle2, FileInput,
  Users, BookmarkPlus, Workflow as WorkflowIcon, Search,
  ChevronUp, ChevronDown, FileStack, Sparkles, Settings2, Info, X,
  AlertTriangle, Pencil,
} from 'lucide-react';
import { toast } from 'sonner';
import { useRegulator } from '@/contexts/RegulatorContext';
import {
  useWorkflows, useWorkflowSteps,
  useCreateWorkflow, useCreateWorkflowWithSteps, useUpdateWorkflow, useDeleteWorkflow, useRetireWorkflow,
  useCreateStep, useUpdateStep, useDeleteStep, useReorderSteps,
  useWorkflowTypeConfigs, filterActiveWorkflowTypes, getWorkflowTypeLabel,
  type Workflow, type WorkflowStep, type WorkflowEntityType, type WorkflowActionType,
  ACTION_LABELS,
} from '@/hooks/useWorkflowEngine';
import { useRoles, type DynamicRole } from '@/hooks/useRoles';
import { useSectors, useSubSectors, useCategories, useServices } from '@/hooks/useMasterConfig';
import { supabase } from '@/integrations/supabase/client';
import { ActionNotificationsEditor } from '@/components/workflows/ActionNotificationsEditor';
import { ApproverConfigEditor } from '@/components/workflows/ApproverConfigEditor';
import { StepActionsEditor } from '@/components/workflows/StepActionsEditor';
import { useStepActions } from '@/hooks/useStepActions';
import { StepEntryNotificationsEditor } from '@/components/workflows/StepEntryNotificationsEditor';
import { Switch } from '@/components/ui/switch';
import { useNotificationTemplates } from '@/hooks/useActionNotifications';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useSearchParams } from 'react-router-dom';
import {
  ALL_REGULATORS, filterWorkflowsByRegulator, normaliseRegulatorFilter,
  workflowListState, workflowRegulatorLabel, workflowRegulatorOptions,
} from '@/lib/workflowListScope';
import Swal from 'sweetalert2';
import { findDuplicateWorkflow, DUPLICATE_WORKFLOW_MESSAGE } from '@/lib/workflowDuplicateCheck';
import {
  fetchSnapshotForWorkflow,
  applyV2SnapshotToWorkflow,
  isV2Snapshot,
  type TemplateSnapshotV2,
  type TemplateStepV2,
} from '@/lib/workflowTemplateSnapshot';
import { WorkflowVersionPanel } from '@/components/workflows/WorkflowVersionPanel';
import { useCan } from '@/hooks/useCan';
import { GuardedButton } from '@/components/auth/GuardedButton';
import { workflowCreationRegulatorError, workflowCreationScope } from '@/lib/workflowCreationScope';

// Legacy ALL_ACTIONS list removed — UI action selection is now restricted to
// ALLOWED_UI_ACTION_TYPES (approve / reject / send_back) in
// `src/hooks/useStepActions.ts`. Legacy action_type rows still load and run.


// ─── Templates ───
type TemplateStep = {
  name: string;
  approver_role: string;
  approver_role_id?: string | null;
  approver_config?: Record<string, unknown>;
  sla_hours?: number;
  allowed_actions?: WorkflowActionType[];
  // v2 fields (optional, present only when template is v2)
  local_id?: string;
  approver_type?: string;
};
type WorkflowTemplate = {
  id: string;
  name: string;
  description: string | null;
  entity_type: string;
  steps: TemplateStep[];
};

function useTemplates() {
  return useQuery({
    queryKey: ['workflow_templates'],
    queryFn: async () => {
      const { data, error } = await supabase
        .from('workflow_templates' as any)
        .select('*')
        .order('created_at', { ascending: false });
      if (error) throw error;
      return ((data || []) as any[]).map(r => ({
        ...r,
        steps: Array.isArray(r.steps) ? r.steps : [],
      })) as WorkflowTemplate[];
    },
  });
}

// ─── Smart default role resolver ───
// Maps a sector to the most relevant regulator role purely by NAME match
// (no hardcoded ids). Falls back to "Super Admin" role if nothing matches.
function resolveDefaultRoleForSector(
  sectorName: string | null | undefined,
  roles: DynamicRole[],
): { role: DynamicRole | null; matched: boolean } {
  const superAdmin =
    roles.find(r => r.name.trim().toLowerCase() === 'super admin') ||
    roles.find(r => r.system_role === 'super_admin') ||
    null;

  if (!sectorName) return { role: superAdmin, matched: false };

  // Tokenize sector (e.g. "Credit Union", "Cooperatives") and try to find
  // a role whose name contains a sector token, preferring "regulator" roles.
  const norm = (s: string) => s.toLowerCase().replace(/[^a-z0-9 ]+/g, ' ').trim();
  const sectorTokens = norm(sectorName)
    .split(/\s+/)
    .filter(t => t.length >= 4); // avoid noise words like "of", "and"

  if (sectorTokens.length === 0) return { role: superAdmin, matched: false };

  // Strip plural "s" for loose matching (Cooperatives -> cooperative)
  const stems = sectorTokens.map(t => t.endsWith('s') ? t.slice(0, -1) : t);

  const candidates = roles.filter(r => {
    const rn = norm(r.name);
    return stems.some(stem => rn.includes(stem));
  });

  if (candidates.length === 0) return { role: superAdmin, matched: false };

  // Prefer roles containing "regulator" (handles common typos like "regualtor" too)
  const preferred =
    candidates.find(r => /regul[au]tor/i.test(r.name)) ||
    candidates[0];

  return { role: preferred, matched: true };
}

export default function WorkflowList() {
  const { regulators, managedRegulatorsFor, managedReady, loadError: regulatorError, retryLoad: retryRegulators } = useRegulator();
  const creationRegulators = managedReady && managedRegulatorsFor ? managedRegulatorsFor('workflow_management') : [];
  // The list is every workflow this account may read (the server decides). It
  // does not depend on the working regulator a browser happens to remember, so
  // the same account sees the same workflows in every browser.
  const { data: workflows = [], isLoading, error: workflowsError, refetch: retryWorkflows } = useWorkflows(null);
  const recoveryError = null;
  const [searchParams, setSearchParams] = useSearchParams();
  const regulatorFilter = normaliseRegulatorFilter(searchParams.get('regulator'), workflows);
  const setRegulatorFilter = (value: string) => {
    const next = new URLSearchParams(searchParams);
    if (value === ALL_REGULATORS) next.delete('regulator'); else next.set('regulator', value);
    setSearchParams(next, { replace: true });
  };
  const visibleWorkflows = useMemo(() => filterWorkflowsByRegulator(workflows, regulatorFilter), [workflows, regulatorFilter]);
  const regulatorOptions = useMemo(() => workflowRegulatorOptions(workflows, regulators), [workflows, regulators]);
  const listState = workflowListState({
    loading: isLoading,
    failed: !!workflowsError,
    total: workflows.length,
    visible: visibleWorkflows.length,
  });
  // Backend contract: workflow/template writes require can_mutate_approval_config
  // (super admin or workflow_management.manage_config); step writes accept
  // workflow_management edit | manage_config | publish (assert_workflow_config_writer).
  const canConfigWorkflows = useCan('workflow_management', 'manage_config');
  const canEditStepsPerm = useCan('workflow_management', 'edit');
  const canPublishWorkflows = useCan('workflow_management', 'publish');
  const canWriteStepsPerm = canEditStepsPerm || canConfigWorkflows || canPublishWorkflows;
  const {
    data: workflowTypeConfigs = [],
    isLoading: typesLoading,
    isError: typesError,
    error: typesErrorObj,
  } = useWorkflowTypeConfigs();
  const { data: dynamicRoles = [], isLoading: rolesLoading, error: rolesError, refetch: retryRoles } = useRoles();
  // Taxonomy for every regulator the account may read: rows name their own
  // sector, and each dialog offers only the sectors of the regulator it works with.
  const { data: sectors = [], isLoading: sectorsLoading } = useSectors();
  const { data: subSectors = [] } = useSubSectors();
  const { data: categories = [] } = useCategories();
  const { data: services = [] } = useServices();
  const sectorsForRegulator = (regulatorId: string | null | undefined) =>
    (sectors as any[]).filter(s => !regulatorId || s.regulator_id === regulatorId);
  const { data: templates = [] } = useTemplates();
  const qc = useQueryClient();

  const createWorkflow = useCreateWorkflow();
  const createWorkflowWithSteps = useCreateWorkflowWithSteps();
  const updateWorkflow = useUpdateWorkflow();
  const deleteWorkflow = useDeleteWorkflow();
  const retireWorkflow = useRetireWorkflow();
  const createStep = useCreateStep();
  const updateStep = useUpdateStep();
  const deleteStep = useDeleteStep();
  const reorderSteps = useReorderSteps();

  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [isEditingSteps, setIsEditingSteps] = useState(false);

  // Always exit edit mode when switching workflows — no edits carry over.
  useEffect(() => {
    setIsEditingSteps(false);
  }, [selectedId]);

  const activeWorkflowTypes = useMemo(
    () => filterActiveWorkflowTypes(workflowTypeConfigs),
    [workflowTypeConfigs],
  );
  const activeTypeKeys = useMemo(
    () => new Set(activeWorkflowTypes.map(t => t.key)),
    [activeWorkflowTypes],
  );
  // Inspection workflows are managed elsewhere; hide the option from the
  // add/edit workflow dialogs without removing the underlying type.
  const visibleWorkflowTypes = useMemo(
    () => activeWorkflowTypes.filter(t => t.key !== 'inspection'),
    [activeWorkflowTypes],
  );

  // Create dialog
  const [createOpen, setCreateOpen] = useState(false);
  const [newName, setNewName] = useState('');
  const [newDesc, setNewDesc] = useState('');
  const [newRegulatorId, setNewRegulatorId] = useState('none');
  const [regulatorSelectionError, setRegulatorSelectionError] = useState<string | null>(null);
  
  const [newEntityType, setNewEntityType] = useState<WorkflowEntityType | ''>('');
  const [newSectorId, setNewSectorId] = useState<string>('none');
  const [newSubSectorId, setNewSubSectorId] = useState<string>('none');
  const [newCategoryId, setNewCategoryId] = useState<string>('none');
  const [newServiceId, setNewServiceId] = useState<string>('none');
  const [seedFromTemplateId, setSeedFromTemplateId] = useState<string>('blank');

  // Edit dialog
  const [editOpen, setEditOpen] = useState(false);
  const [editTarget, setEditTarget] = useState<Workflow | null>(null);
  const [editName, setEditName] = useState('');
  const [editDesc, setEditDesc] = useState('');
  
  const [editEntityType, setEditEntityType] = useState<WorkflowEntityType | ''>('');
  const [editSectorId, setEditSectorId] = useState<string>('none');
  const [editSubSectorId, setEditSubSectorId] = useState<string>('none');
  const [editCategoryId, setEditCategoryId] = useState<string>('none');
  const [editServiceId, setEditServiceId] = useState<string>('none');

  // Templates dialog
  const [templatesOpen, setTemplatesOpen] = useState(false);

  const changeCreationRegulator = (value: string) => {
    const scope = workflowCreationScope(value);
    setNewRegulatorId(scope.regulatorId);
    setNewSectorId(scope.sectorId);
    setNewSubSectorId(scope.subSectorId);
    setNewCategoryId(scope.categoryId);
    setNewServiceId(scope.serviceId);
    setRegulatorSelectionError(null);
  };
  const creationRegulatorError = workflowCreationRegulatorError({
    regulatorId: newRegulatorId, regulators: creationRegulators,
    ready: !!managedReady, failed: !!regulatorError,
  });

  // Default the create form's Used For to the first visible type as soon as config loads.
  useEffect(() => {
    if (!createOpen) return;
    if (!newEntityType && visibleWorkflowTypes.length > 0) {
      setNewEntityType(visibleWorkflowTypes[0].key);
    }
  }, [createOpen, visibleWorkflowTypes, newEntityType]);

  const selectedWorkflow = workflows.find(w => w.id === selectedId) || null;
  const { data: steps = [], isLoading: stepsLoading, error: stepsError, refetch: retrySteps } = useWorkflowSteps(selectedId);
  const canEditSteps = canWriteStepsPerm && !stepsLoading && !stepsError && !rolesLoading && !rolesError;

  const roleLabel = (sysRole: string) =>
    dynamicRoles.find(r => r.system_role === sysRole)?.name || sysRole;

  const stepRoleLabel = (step: { approver_role: string; approver_role_id?: string | null }) => {
    if (step.approver_role_id) {
      const byId = dynamicRoles.find(r => r.id === step.approver_role_id);
      if (byId) return byId.name;
      return 'Configured role missing';
    }
    return `Legacy role: ${roleLabel(step.approver_role)}`;
  };

  // Live preview of which role will be auto-assigned to Step 1
  const selectedSectorName = useMemo(
    () => (sectors as any[]).find(s => s.id === newSectorId)?.name as string | undefined,
    [sectors, newSectorId],
  );
  const defaultRolePreview = useMemo(
    () => resolveDefaultRoleForSector(selectedSectorName, dynamicRoles),
    [selectedSectorName, dynamicRoles],
  );

  // ── Gate flags ──
  const noActiveTypes = !typesLoading && !typesError && visibleWorkflowTypes.length === 0;
  const noRoles = !rolesLoading && dynamicRoles.length === 0;
  const createDisabled =
    !canConfigWorkflows || typesLoading || typesError || noActiveTypes || rolesLoading || !!rolesError || noRoles || !!workflowsError || !!recoveryError;
  const createDisabledReason = typesError
    ? 'Workflow type configuration failed to load. Refresh the page or contact an administrator.'
    : noActiveTypes
      ? 'No active workflow types are configured.'
      : noRoles
        ? 'No roles configured. Create at least one role before building a workflow.'
        : null;

  const handleCreate = async () => {
    if (createDisabled) return;
    if (creationRegulatorError) {
      setRegulatorSelectionError(creationRegulatorError);
      return;
    }
    if (!newName.trim()) {
      toast.error('Please give the workflow a name');
      return;
    }
    if (!newEntityType || !activeTypeKeys.has(newEntityType as WorkflowEntityType)) {
      toast.error('Pick a valid, currently active Used For.');
      return;
    }
    // Pre-validate a role exists BEFORE creating the workflow to avoid orphans.
    const sectorId = newSectorId !== 'none' ? newSectorId : null;
    const subSectorId = newSubSectorId !== 'none' ? newSubSectorId : null;
    const categoryId = newCategoryId !== 'none' ? newCategoryId : null;
    const serviceId = newServiceId !== 'none' ? newServiceId : null;
    const sectorName = (sectors as any[]).find(s => s.id === sectorId)?.name as string | undefined;
    const { role: defaultRole, matched } = resolveDefaultRoleForSector(sectorName, dynamicRoles);
    const fallbackRole = defaultRole || dynamicRoles[0];
    if (!fallbackRole) {
      toast.error('No roles configured. Please create at least one role before building a workflow.');
      return;
    }

    // Pre-validate template (if any) resolves at least one step.
    let templateSteps: TemplateStep[] | null = null;
    if (seedFromTemplateId !== 'blank') {
      const tpl = templates.find(t => t.id === seedFromTemplateId);
      if (!tpl || !tpl.steps?.length) {
        toast.error('Selected template has no steps. Pick another template or start blank.');
        return;
      }
      templateSteps = tpl.steps;
    }

    // Duplicate guard — Scope + Used For must be unique per regulator.
    const dup = findDuplicateWorkflow(workflows, {
      regulator_id: newRegulatorId,
      sector_id: sectorId,
      sub_sector_id: subSectorId,
      category_id: categoryId,
      service_id: serviceId,
      entity_type: newEntityType,
    });
    if (dup) {
      toast.error(DUPLICATE_WORKFLOW_MESSAGE, {
        description: `Existing workflow: "${dup.name}"`,
      });
      return;
    }

    // Build the step payload up front so the RPC can insert workflow + steps
    // atomically. If the RPC rejects any step the entire creation rolls back
    // in Postgres — no possibility of an orphan workflow.
    type AtomicStep = {
      step_order: number;
      name: string;
      approver_role: any;
      approver_role_id: string;
      sla_hours: number;
      allowed_actions: WorkflowActionType[];
      approver_config: { role_ids: string[] };
    };
    const stepsPayload: AtomicStep[] = templateSteps
      ? templateSteps.map((s, i) => {
          const tplRole = (s.approver_role_id ? dynamicRoles.find(r => r.id === s.approver_role_id) : null)
            || dynamicRoles.find(r => r.system_role === s.approver_role)
            || fallbackRole;
          const tplAllowed = Array.isArray(s.allowed_actions) && s.allowed_actions.length > 0
            ? (s.allowed_actions as WorkflowActionType[])
            : (['approve', 'reject', 'send_back'] as WorkflowActionType[]);
          return {
            step_order: i + 1,
            name: s.name || `Step ${i + 1}`,
            approver_role: ((tplRole.system_role || 'admin') as any),
            approver_role_id: tplRole.id,
            approver_config: { role_ids: [tplRole.id] },
            sla_hours: s.sla_hours || 48,
            allowed_actions: tplAllowed,
          };
        })
      : [{
          step_order: 1,
          name: fallbackRole.name ? `${fallbackRole.name} Review` : 'Step 1',
          approver_role: ((fallbackRole.system_role || 'admin') as any),
          approver_role_id: fallbackRole.id,
          approver_config: { role_ids: [fallbackRole.id] },
          sla_hours: 48,
          allowed_actions: ['approve', 'reject', 'send_back'] as WorkflowActionType[],
        }];

    // Detect v2 template — if so, we'll create the workflow first then apply
    // the full snapshot (preserving approver_type, per-action routing, notifications).
    const v2Steps: TemplateStepV2[] | null =
      templateSteps && isV2Snapshot(templateSteps) ? (templateSteps as unknown as TemplateStepV2[]) : null;

    try {
      let workflowId: string;
      if (v2Steps) {
        // Workflow-only insert via useCreateWorkflow, then apply snapshot.
        const wf = await createWorkflow.mutateAsync({
          name: newName.trim(),
          description: newDesc.trim() || undefined,
          license_type: 'general',
          entity_type: newEntityType as WorkflowEntityType,
          regulator_id: newRegulatorId,
          sector_id: sectorId,
          sub_sector_id: subSectorId,
          category_id: categoryId,
          service_id: serviceId,
        });
        workflowId = wf.id;
        await applyV2SnapshotToWorkflow({
          workflowId,
          snapshot: { version: 2, steps: v2Steps },
          fallbackRoleId: fallbackRole.id,
          fallbackSystemRole: fallbackRole.system_role || 'admin',
          validRoleIds: new Set(dynamicRoles.map(r => r.id)),
          roleIdBySystemRole: Object.fromEntries(dynamicRoles.map(r => [r.system_role, r.id])),
        });
        qc.invalidateQueries({ queryKey: ['approval_steps'] });
      } else {
        workflowId = await createWorkflowWithSteps.mutateAsync({
          workflow: {
            name: newName.trim(),
            description: newDesc.trim() || undefined,
            license_type: 'general',
            entity_type: newEntityType as WorkflowEntityType,
            regulator_id: newRegulatorId,
            sector_id: sectorId,
            sub_sector_id: subSectorId,
            category_id: categoryId,
            service_id: serviceId,
          },
          steps: stepsPayload,
        });
      }

      toast.success('Workflow created');
      if (!templateSteps && sectorName) {
        toast.success(
          matched
            ? `Step 1 auto-assigned to "${fallbackRole.name}" based on sector`
            : `No matching regulator role for "${sectorName}" — defaulted to "${fallbackRole.name}"`,
        );
      }
      setSelectedId(workflowId);
      setCreateOpen(false);
      setNewName(''); setNewDesc('');
      changeCreationRegulator('none');
      setNewEntityType(visibleWorkflowTypes[0]?.key ?? '');
      setNewSectorId('none'); setNewSubSectorId('none'); setNewCategoryId('none'); setNewServiceId('none');
      setSeedFromTemplateId('blank');
    } catch (err: any) {
      // No client-side rollback needed — the RPC ran in a single transaction,
      // so a failure means nothing was inserted.
      toast.error(err?.message || 'Failed to create workflow');
    }
  };

  // Count workflow_instances referencing this workflow before allowing hard delete.
  const fetchInstanceCount = async (workflowId: string): Promise<number> => {
    const { count, error } = await supabase
      .from('workflow_instances')
      .select('id', { count: 'exact', head: true })
      .eq('workflow_id', workflowId);
    if (error) throw error;
    return count ?? 0;
  };

  const handleDelete = async (wf: Workflow) => {
    if (!canConfigWorkflows) return;
    let depCount = 0;
    try { depCount = await fetchInstanceCount(wf.id); }
    catch (err: any) { toast.error(err.message); return; }

    if (depCount > 0) {
      const res = await Swal.fire({
        title: 'Cannot delete — workflow has case history',
        html: `<p>"<strong>${escapeHtml(wf.name)}</strong>" has <strong>${depCount}</strong> active or historical case${depCount === 1 ? '' : 's'} recorded against it.</p><p style="margin-top:8px">Retire it instead. Retirement stops it being used for new cases while preserving the definition, every version, all steps and the full case history.</p>`,
        icon: 'warning',
        input: 'textarea',
        inputLabel: 'Reason for retirement',
        inputPlaceholder: 'Why is this workflow being retired?',
        inputValidator: value => (value && value.trim().length >= 10 ? undefined : 'Record a reason of at least 10 characters'),
        showCancelButton: true,
        confirmButtonText: 'Retire workflow',
        cancelButtonText: 'Cancel',
      });
      if (res.isConfirmed && typeof res.value === 'string') {
        try {
          await retireWorkflow.mutateAsync({ id: wf.id, reason: res.value.trim() });
          toast.success('Workflow retired — history preserved');
        } catch (err: any) { toast.error(err.message); }
      }
      return;
    }

    const res = await Swal.fire({
      title: 'Delete workflow?',
      text: `"${wf.name}" and all its steps will be permanently removed. The server will refuse if any case history exists.`,
      icon: 'warning',
      showCancelButton: true,
      confirmButtonText: 'Delete',
      confirmButtonColor: 'hsl(0 84% 60%)',
    });
    if (!res.isConfirmed) return;
    try {
      await deleteWorkflow.mutateAsync(wf.id);
      if (selectedId === wf.id) setSelectedId(null);
      toast.success('Workflow deleted');
    } catch (err: any) {
      toast.error(err.message);
    }
  };


  const handleToggleActive = async (wf: Workflow) => {
    if (!canConfigWorkflows) return;
    // Turning OFF: warn if it has live instances, but allow.
    if (wf.is_active) {
      let depCount = 0;
      try { depCount = await fetchInstanceCount(wf.id); } catch { /* non-fatal */ }
      if (depCount > 0) {
        const res = await Swal.fire({
          title: 'Turn off this workflow?',
          html: `<p>${depCount} workflow instance${depCount === 1 ? '' : 's'} reference this workflow. They will keep running, but new submissions in this scope will not be routed.</p>`,
          icon: 'warning',
          showCancelButton: true,
          confirmButtonText: 'Turn Off',
        });
        if (!res.isConfirmed) return;
      }
      try {
        await updateWorkflow.mutateAsync({ id: wf.id, is_active: false } as any);
        toast.success('Workflow turned off');
      } catch (err: any) { toast.error(err.message); }
      return;
    }

    // Turning ON: validate type is active, no duplicate active, ≥1 step, every step has a role + ≥1 allowed action.
    if (!activeTypeKeys.has(wf.entity_type as WorkflowEntityType)) {
      toast.error('This workflow uses an inactive type. Update its Used For before turning it on.');
      return;
    }
    const dup = findDuplicateWorkflow(
      workflows.filter(w => w.is_active),
      {
        regulator_id: wf.regulator_id,
        sector_id: wf.sector_id,
        sub_sector_id: wf.sub_sector_id ?? null,
        category_id: wf.category_id ?? null,
        service_id: wf.service_id ?? null,
        entity_type: wf.entity_type,
      },
      wf.id,
    );
    if (dup) {
      toast.error(DUPLICATE_WORKFLOW_MESSAGE, {
        description: `Another active workflow exists in this scope: "${dup.name}".`,
      });
      return;
    }
    const { data: wfSteps, error: stepsErr } = await supabase
      .from('approval_steps')
      .select('id, approver_role_id, approver_role, allowed_actions')
      .eq('workflow_id', wf.id);
    if (stepsErr) { toast.error(stepsErr.message); return; }
    if (!wfSteps || wfSteps.length === 0) {
      toast.error('Add at least one step before turning this workflow on.');
      return;
    }
    const roleIds = new Set(dynamicRoles.map(r => r.id));
    const invalid = wfSteps.filter(s =>
      !s.approver_role_id ||
      !roleIds.has(s.approver_role_id as string) ||
      !Array.isArray(s.allowed_actions) ||
      (s.allowed_actions as any[]).length === 0
    );
    if (invalid.length > 0) {
      toast.error(`${invalid.length} step${invalid.length === 1 ? '' : 's'} need${invalid.length === 1 ? 's' : ''} a valid role and at least one allowed action.`);
      return;
    }
    try {
      await updateWorkflow.mutateAsync({ id: wf.id, is_active: true } as any);
      toast.success('Workflow turned on');
    } catch (err: any) { toast.error(err.message); }
  };

  // ── Edit workflow metadata ──
  const openEdit = (wf: Workflow) => {
    if (!canConfigWorkflows) return;
    setEditTarget(wf);
    setEditName(wf.name);
    setEditDesc(wf.description || '');
    
    setEditEntityType(wf.entity_type as WorkflowEntityType);
    setEditSectorId(wf.sector_id || 'none');
    setEditSubSectorId(wf.sub_sector_id || 'none');
    setEditCategoryId(wf.category_id || 'none');
    setEditServiceId(wf.service_id || 'none');
    setEditOpen(true);
  };

  const openWorkflowBuilder = (wf: Workflow) => {
    setSelectedId(wf.id);
    setIsEditingSteps(canWriteStepsPerm);
  };

  const handleEditSave = async () => {
    if (!canConfigWorkflows || !editTarget) return;
    if (!editName.trim()) {
      toast.error('Name is required.');
      return;
    }
    if (!editEntityType || !activeTypeKeys.has(editEntityType as WorkflowEntityType)) {
      toast.error('Pick a valid, currently active Used For.');
      return;
    }

    const sectorId = editSectorId !== 'none' ? editSectorId : null;
    const subSectorId = editSubSectorId !== 'none' ? editSubSectorId : null;
    const categoryId = editCategoryId !== 'none' ? editCategoryId : null;
    const serviceId = editServiceId !== 'none' ? editServiceId : null;
    const scopeChanged =
      sectorId !== editTarget.sector_id ||
      subSectorId !== (editTarget.sub_sector_id ?? null) ||
      categoryId !== (editTarget.category_id ?? null) ||
      serviceId !== (editTarget.service_id ?? null) ||
      editEntityType !== editTarget.entity_type;

    // Duplicate guard for the new scope, excluding self.
    const dup = findDuplicateWorkflow(workflows, {
      regulator_id: editTarget.regulator_id,
      sector_id: sectorId,
      sub_sector_id: subSectorId,
      category_id: categoryId,
      service_id: serviceId,
      entity_type: editEntityType,
    }, editTarget.id);
    if (dup) {
      toast.error(DUPLICATE_WORKFLOW_MESSAGE, {
        description: `Existing workflow: "${dup.name}"`,
      });
      return;
    }

    if (scopeChanged) {
      let depCount = 0;
      try { depCount = await fetchInstanceCount(editTarget.id); } catch { /* non-fatal */ }
      if (depCount > 0) {
        const res = await Swal.fire({
          title: 'Change scope?',
          html: `<p>This workflow has <strong>${depCount}</strong> in-flight or historical instance${depCount === 1 ? '' : 's'}. Changing scope or Used For may break routing for them.</p>`,
          icon: 'warning',
          showCancelButton: true,
          confirmButtonText: 'Change anyway',
        });
        if (!res.isConfirmed) return;
      }
    }

    try {
      await updateWorkflow.mutateAsync({
        id: editTarget.id,
        name: editName.trim(),
        description: editDesc.trim() || null,
        // license_type intentionally not updated — column preserved for
        // backward compatibility, but no longer editable in the UI.
        entity_type: editEntityType,
        sector_id: sectorId,
        sub_sector_id: subSectorId,
        category_id: categoryId,
        service_id: serviceId,
      } as any);
      toast.success('Workflow updated');
      setEditOpen(false);
      setEditTarget(null);
    } catch (err: any) {
      toast.error(err.message);
    }
  };



  const handleAddStep = async () => {
    if (!canEditSteps || !selectedId) return;
    const lastStep = steps[steps.length - 1];
    const lastRoleId = lastStep?.approver_role_id || null;
    const lastRole = lastRoleId
      ? dynamicRoles.find(r => r.id === lastRoleId)
      : dynamicRoles[0];
    if (!lastRole) {
      toast.error('No roles configured. Please create at least one role.');
      return;
    }
    try {
      await createStep.mutateAsync({
        workflow_id: selectedId,
        step_order: steps.length + 1,
        name: `Step ${steps.length + 1}`,
        approver_role: (lastRole.system_role || 'admin') as any,
        approver_role_id: lastRole.id,
        approver_config: { role_ids: [lastRole.id] },
        sla_hours: 48,
        allowed_actions: ['approve', 'reject', 'send_back'],
      } as any);
    } catch (err: any) {
      toast.error(err.message);
    }
  };

  const handleMove = async (idx: number, dir: -1 | 1) => {
    if (!canEditSteps) return;
    const target = idx + dir;
    if (target < 0 || target >= steps.length) return;
    const reordered = [...steps];
    const [moved] = reordered.splice(idx, 1);
    reordered.splice(target, 0, moved);
    const updates = reordered.map((s, i) => ({ id: s.id, step_order: i + 1 }));
    try {
      await reorderSteps.mutateAsync(updates);
    } catch (err: any) {
      toast.error(err.message);
    }
  };

  const handleSaveAsTemplate = async () => {
    if (!canConfigWorkflows || stepsLoading || stepsError || rolesLoading || rolesError) return;
    if (!selectedWorkflow || steps.length === 0) {
      toast.error('Add at least one step first');
      return;
    }
    const { value: name } = await Swal.fire({
      title: 'Save as template',
      input: 'text',
      inputLabel: 'Template name',
      inputValue: `${selectedWorkflow.name} template`,
      showCancelButton: true,
      confirmButtonText: 'Save',
      inputValidator: (v) => (!v?.trim() ? 'Name is required' : undefined),
    });
    if (!name) return;

    let snapshot: TemplateSnapshotV2;
    try {
      snapshot = await fetchSnapshotForWorkflow(selectedWorkflow.id);
    } catch (e: any) {
      toast.error(e?.message || 'Failed to capture workflow snapshot');
      return;
    }

    const trimmedName = String(name).trim();

    // Pre-check: block duplicate template names (case-insensitive).
    const { data: existing, error: dupErr } = await supabase
      .from('workflow_templates' as any)
      .select('id')
      .ilike('name', trimmedName)
      .limit(1);
    if (dupErr) { toast.error(dupErr.message); return; }
    if (existing && existing.length > 0) {
      toast.error('A template with this name already exists');
      return;
    }

    const payload = {
      name: trimmedName,
      description: selectedWorkflow.description,
      entity_type: selectedWorkflow.entity_type,
      // Snapshot is v2; per-step it also carries `approver_role` so the
      // template-list badges keep rendering against legacy expectations.
      steps: snapshot.steps,
    };
    const { error } = await supabase.from('workflow_templates' as any).insert(payload as any);
    if (error) {
      if ((error as any).code === '23505') {
        toast.error('A template with this name already exists');
      } else {
        toast.error(error.message);
      }
      return;
    }
    qc.invalidateQueries({ queryKey: ['workflow_templates'] });
    toast.success('Template saved');
  };

  const handleDeleteTemplate = async (t: WorkflowTemplate) => {
    if (!canConfigWorkflows) return;
    const res = await Swal.fire({
      title: 'Delete template?',
      text: t.name,
      icon: 'warning',
      showCancelButton: true,
      confirmButtonText: 'Delete',
      confirmButtonColor: 'hsl(0 84% 60%)',
    });
    if (!res.isConfirmed) return;
    const { error } = await supabase.from('workflow_templates' as any).delete().eq('id', t.id);
    if (error) { toast.error(error.message); return; }
    qc.invalidateQueries({ queryKey: ['workflow_templates'] });
    toast.success('Template deleted');
  };

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader
          title="Approval Workflows"
          description="Define who approves what — in plain steps. Anyone with the chosen role can approve."
          actions={
            <div className="flex items-center gap-2">
              <Button variant="outline" onClick={() => setTemplatesOpen(true)}>
                <FileStack className="h-4 w-4 mr-2" /> Templates
              </Button>
              <GuardedButton module="workflow_management" action="manage_config"
                onClick={() => { changeCreationRegulator('none'); setCreateOpen(true); }}
                disabled={createDisabled}
                title={createDisabledReason || undefined}
              >
                <Plus className="h-4 w-4 mr-2" /> New Workflow
              </GuardedButton>
            </div>
          }
        />

        {createDisabledReason && (
          <div className="rounded-md border border-warning/40 bg-warning/10 text-warning-foreground p-3 flex items-start gap-2">
            <AlertTriangle className="h-4 w-4 text-warning mt-0.5 shrink-0" />
            <div className="text-sm">
              <p className="font-medium text-foreground">Workflow creation is disabled</p>
              <p className="text-muted-foreground">{createDisabledReason}</p>
              {typesError && typesErrorObj && (
                <p className="text-xs text-muted-foreground mt-1">
                  {(typesErrorObj as Error).message}
                </p>
              )}
            </div>
          </div>
        )}


        <div className="space-y-6">
          {/* Workflow List — full width */}
          <div className="w-full">
            <Card>
              <CardHeader className="pb-3">
                <CardTitle className="text-base flex items-center gap-2">
                  <GitBranch className="h-4 w-4 text-primary" />
                  <span>Workflows</span>
                  <div className="ml-auto flex items-center gap-2">
                    {regulatorOptions.length > 0 && (
                      <Select value={regulatorFilter} onValueChange={setRegulatorFilter}>
                        <SelectTrigger className="h-8 w-72 font-normal" aria-label="Filter workflows by regulator" data-testid="workflow-regulator-filter">
                          <SelectValue />
                        </SelectTrigger>
                        <SelectContent>
                          <SelectItem value={ALL_REGULATORS}>All regulators ({workflows.length})</SelectItem>
                          {regulatorOptions.map(o => (
                            <SelectItem key={o.value} value={o.value}>{o.label} ({o.count})</SelectItem>
                          ))}
                        </SelectContent>
                      </Select>
                    )}
                    <Badge variant="secondary" data-testid="workflow-count">{visibleWorkflows.length}</Badge>
                  </div>
                </CardTitle>
              </CardHeader>
              <CardContent className="space-y-2">
                {listState === 'loading' ? (
                  <p role="status" className="text-muted-foreground text-center py-8 text-sm">Loading workflows…</p>
                ) : listState === 'error' ? (
                  <div role="alert" className="flex items-center justify-between gap-4 rounded-md border border-destructive/40 bg-destructive/5 p-4 text-sm">
                    <span>{workflowsError ? 'Unable to load workflows.' : 'Unable to load regulators, so the workflow list cannot be shown.'}</span>
                    <Button variant="outline" size="sm" onClick={() => { if (workflowsError) void retryWorkflows(); if (regulatorError) retryRegulators?.(); }}>Retry</Button>
                  </div>
                ) : listState === 'filtered-empty' ? (
                  <div className="text-center py-8">
                    <WorkflowIcon className="h-10 w-10 mx-auto text-muted-foreground/40 mb-2" />
                    <p className="text-sm text-muted-foreground">No workflows match the selected regulator.</p>
                    <Button variant="outline" size="sm" className="mt-3" onClick={() => setRegulatorFilter(ALL_REGULATORS)}>Show all regulators</Button>
                  </div>
                ) : listState === 'empty' ? (
                  <div className="text-center py-8">
                    <WorkflowIcon className="h-10 w-10 mx-auto text-muted-foreground/40 mb-2" />
                    <p className="text-sm text-muted-foreground">No workflows are available to your account yet.</p>
                    {!recoveryError && !createDisabled && (
                      <GuardedButton module="workflow_management" action="manage_config" variant="outline" size="sm" className="mt-3" onClick={() => { changeCreationRegulator('none'); setCreateOpen(true); }}>
                        <Plus className="h-3.5 w-3.5 mr-1" /> Create First Workflow
                      </GuardedButton>
                    )}
                  </div>
                ) : (
                  <Accordion
                    type="single"
                    collapsible
                    value={selectedId ?? ''}
                    onValueChange={(v) => setSelectedId(v || null)}
                    className="space-y-2"
                  >
                    {visibleWorkflows.map(wf => {
                      const typeIsKnown = activeTypeKeys.has(wf.entity_type as WorkflowEntityType);
                      const isSelected = selectedId === wf.id;
                      return (
                        <AccordionItem
                          key={wf.id}
                          value={wf.id}
                          className={`relative rounded-lg border-2 bg-card overflow-hidden transition-all duration-200 ${
                            isSelected
                              ? 'border-primary bg-primary/[0.06] shadow-md ring-1 ring-primary/30'
                              : 'border-border hover:border-primary/50 hover:bg-muted/40 hover:shadow-sm'
                          }`}
                        >
                          {isSelected && (
                            <span
                              aria-hidden
                              className="absolute left-0 top-0 bottom-0 w-1.5 bg-primary"
                            />
                          )}
                          <div className="flex flex-wrap items-center justify-between gap-2 pr-3">
                            <AccordionTrigger
                              className="flex-1 px-4 py-4 hover:no-underline text-sm focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 [&>svg]:hidden group"
                            >
                              <div className="flex items-center gap-3 w-full min-w-0 text-left">
                                <div
                                  className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-full border-2 transition-all duration-200 ${
                                    isSelected
                                      ? 'border-primary bg-primary text-primary-foreground rotate-180'
                                      : 'border-primary/40 bg-background text-primary group-hover:border-primary group-hover:bg-primary/10'
                                  }`}
                                  aria-hidden
                                >
                                  <ChevronDown className="h-5 w-5" strokeWidth={2.5} />
                                </div>
                                <div className="flex-1 min-w-0">
                                  <div className="flex items-center gap-2 flex-wrap">
                                    <p className="font-semibold text-foreground truncate">{wf.name}</p>
                                    <Badge
                                      variant={wf.is_active ? 'default' : 'secondary'}
                                      className="text-[10px]"
                                      title={
                                        wf.is_active
                                          ? 'Active workflows are used to route new matching submissions.'
                                          : 'Inactive workflows are saved but not used for new matching submissions.'
                                      }
                                    >
                                      {wf.is_active ? 'Active' : 'Inactive'}
                                    </Badge>
                                  </div>
                                  <div className="flex items-center gap-1.5 mt-1.5 flex-wrap">
                                    <Badge variant="outline" className="text-[10px]">
                                      {getWorkflowTypeLabel(wf.entity_type, workflowTypeConfigs)}
                                    </Badge>
                                    {!typeIsKnown && (
                                      <Badge variant="outline" className="text-[10px] border-warning/40 text-warning">
                                        Legacy type
                                      </Badge>
                                    )}
                                    <Badge variant="outline" className="text-[10px]" data-testid="workflow-regulator">
                                      {workflowRegulatorLabel(wf.regulator_id, regulators)}
                                    </Badge>
                                    {wf.sector_id && (
                                      <span className="text-[10px] text-muted-foreground">
                                        {(sectors as any[]).find(s => s.id === wf.sector_id)?.name}
                                      </span>
                                    )}
                                    {(wf as any).step_count != null && (
                                      <Badge variant="secondary" className="text-[10px]">
                                        {(wf as any).step_count} step{(wf as any).step_count === 1 ? '' : 's'}
                                      </Badge>
                                    )}
                                  </div>
                                </div>
                                <span
                                  className={`hidden lg:inline-block text-[11px] font-medium shrink-0 transition-colors ${
                                    isSelected ? 'text-primary' : 'text-muted-foreground group-hover:text-primary'
                                  }`}
                                >
                                  {isSelected ? 'Click to collapse' : 'Click to expand'}
                                </span>
                              </div>
                            </AccordionTrigger>
                            <div className="flex flex-wrap items-center gap-1 shrink-0 py-3">
                              <Button
                                variant="ghost"
                                size="sm"
                                className="h-6 px-2 text-[11px]"
                                onClick={e => { e.stopPropagation(); openWorkflowBuilder(wf); }}
                                aria-label={`Open workflow builder for ${wf.name}`}
                                title="Open workflow builder"
                              >
                                <Settings2 className="h-3 w-3 mr-1" /> Builder
                              </Button>
                              {canConfigWorkflows && (<>
                              <Button
                                variant="ghost"
                                size="icon"
                                className="h-6 w-6"
                                onClick={e => { e.stopPropagation(); openEdit(wf); }}
                                aria-label={`Edit workflow ${wf.name}`}
                                title="Edit workflow"
                              >
                                <Pencil className="h-3 w-3" />
                              </Button>
                              <Button
                                variant="ghost"
                                size="icon"
                                className="h-6 w-6 text-destructive"
                                onClick={e => { e.stopPropagation(); handleDelete(wf); }}
                                aria-label={`Delete workflow ${wf.name}`}
                              >
                                <Trash2 className="h-3 w-3" />
                              </Button>
                              </>)}
                            </div>
                          </div>
                          <AccordionContent className="px-4 border-t-2 border-primary/30 bg-muted/20">
                            {isSelected && selectedWorkflow && (
                              <div className="space-y-4 pt-4 pb-2">
                                <div className="flex items-start justify-between gap-3 flex-wrap">
                                  <div className="min-w-0">
                                    <CardDescription>
                                      {getWorkflowTypeLabel(selectedWorkflow.entity_type, workflowTypeConfigs)} ·
                                      {' '}{steps.length} step{steps.length === 1 ? '' : 's'} · Anyone in the chosen role can approve
                                      {isEditingSteps && (
                                        <span className="ml-2 text-warning font-medium">· Editing — changes save automatically</span>
                                      )}
                                    </CardDescription>
                                  </div>
                                  <div className="flex items-center gap-2 flex-wrap">
                                    {canConfigWorkflows && (
                                      <Button variant="outline" size="sm" onClick={() => handleToggleActive(selectedWorkflow)}>
                                        {selectedWorkflow.is_active ? 'Turn Off' : 'Turn On'}
                                      </Button>
                                    )}
                                    {canConfigWorkflows && (
                                      <Button data-rbac="workflow_management.manage_config" variant="outline" size="sm" onClick={handleSaveAsTemplate} disabled={stepsLoading || !!stepsError || rolesLoading || !!rolesError}>
                                        <BookmarkPlus className="h-3.5 w-3.5 mr-1" /> Save as Template
                                      </Button>
                                    )}
                                    {!canEditSteps ? null : !isEditingSteps ? (
                                      <Button data-rbac="workflow_management.edit" size="sm" onClick={() => setIsEditingSteps(true)}>
                                        <Pencil className="h-3.5 w-3.5 mr-1" /> Edit Steps
                                      </Button>
                                    ) : (
                                      <>
                                        <Button data-rbac="workflow_management.edit" size="sm" variant="outline" onClick={handleAddStep}>
                                          <Plus className="h-3.5 w-3.5 mr-1" /> Add Step
                                        </Button>
                                        <Button size="sm" onClick={() => setIsEditingSteps(false)}>
                                          <CheckCircle2 className="h-3.5 w-3.5 mr-1" /> Done
                                        </Button>
                                      </>
                                    )}
                                  </div>
                                </div>
                                <WorkflowVersionPanel workflowId={selectedWorkflow.id} workflowName={selectedWorkflow.name} />
                                {stepsLoading ? (
                                  <p className="text-muted-foreground text-center py-8 text-sm">Loading...</p>
                                ) : stepsError || rolesError ? (
                                  <div role="alert" className="flex items-center justify-between gap-4 rounded-md border border-destructive/40 bg-destructive/5 p-4 text-sm">
                                    <span>{stepsError ? 'Unable to load workflow steps.' : 'Unable to load roles.'} Editing is unavailable.</span>
                                    <Button variant="outline" size="sm" onClick={() => { if (stepsError) void retrySteps(); if (rolesError) void retryRoles(); }}>Retry</Button>
                                  </div>
                                ) : (
                                  <TimelineBuilder
                                    steps={steps}
                                    dynamicRoles={dynamicRoles}
                                    roleLabel={roleLabel}
                                    stepRoleLabel={stepRoleLabel}
                                    isEditing={isEditingSteps && canEditSteps}
                                    onUpdate={(id, u) => canEditSteps ? updateStep.mutateAsync({ id, ...u } as any).then(() => undefined) : Promise.resolve()}
                                    onDelete={(id) => { if (canEditSteps) deleteStep.mutate(id); }}
                                    onMove={handleMove}
                                    onAdd={handleAddStep}
                                    entityType={selectedWorkflow.entity_type}
                                  />
                                )}
                              </div>
                            )}
                          </AccordionContent>
                        </AccordionItem>
                      );
                    })}
                  </Accordion>
                )}


              </CardContent>
            </Card>
          </div>

        </div>
      </div>


      {/* Create Dialog */}
      <Dialog open={createOpen} onOpenChange={setCreateOpen}>
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle>New Workflow</DialogTitle>
            <DialogDescription>Just the basics — you can add steps next.</DialogDescription>
          </DialogHeader>
          <div className="space-y-4">
            <div>
              <Label htmlFor="new-workflow-regulator">Regulator <span className="text-destructive">*</span></Label>
              <Select value={newRegulatorId} onValueChange={changeCreationRegulator}
                disabled={!managedReady || !!regulatorError || creationRegulators.length === 0}>
                <SelectTrigger id="new-workflow-regulator" aria-invalid={!!regulatorSelectionError}
                  aria-describedby={regulatorSelectionError ? 'new-workflow-regulator-error' : undefined}>
                  <SelectValue placeholder="Select regulator" />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Select regulator</SelectItem>
                  {creationRegulators.map(r => <SelectItem key={r.id} value={r.id}>{r.name}</SelectItem>)}
                </SelectContent>
              </Select>
              {regulatorError ? (
                <div role="alert" className="mt-2 flex items-center justify-between gap-2 text-sm text-destructive">
                  <span>Unable to load regulator choices.</span>
                  <Button variant="outline" size="sm" onClick={() => retryRegulators?.()}>Retry</Button>
                </div>
              ) : !managedReady ? (
                <p role="status" className="mt-2 text-sm text-muted-foreground">Loading regulator choices…</p>
              ) : creationRegulators.length === 0 ? (
                <p role="alert" className="mt-2 text-sm text-destructive">You are not authorised to create workflows for any regulator.</p>
              ) : regulatorSelectionError ? (
                <p id="new-workflow-regulator-error" role="alert" className="mt-2 text-sm text-destructive">{regulatorSelectionError}</p>
              ) : null}
            </div>
            <div>
              <Label>Workflow Name <span className="text-destructive">*</span></Label>
              <Input value={newName} onChange={e => setNewName(e.target.value)} placeholder="e.g., New License Approval" />
            </div>
            <div>
              <Label>Used For <span className="text-destructive">*</span></Label>
              <Select
                value={newEntityType || undefined}
                onValueChange={v => setNewEntityType(v as WorkflowEntityType)}
                disabled={visibleWorkflowTypes.length === 0}
              >
                <SelectTrigger><SelectValue placeholder="Select…" /></SelectTrigger>
                <SelectContent>
                  {visibleWorkflowTypes.map((workflowType) => (
                    <SelectItem key={workflowType.key} value={workflowType.key}>{workflowType.display_label}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>


            <div>
              <Label>Sector</Label>
              <Select
                value={newSectorId}
                onValueChange={(v) => {
                  setNewSectorId(v);
                  setNewSubSectorId('none');
                  setNewCategoryId('none');
                  setNewServiceId('none');
                }}
              >
                <SelectTrigger><SelectValue placeholder="Select a sector" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">All sectors</SelectItem>
                  {sectorsForRegulator(newRegulatorId).map(s => (
                    <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
              {seedFromTemplateId === 'blank' && (
                <div className="mt-2 flex items-start gap-2 rounded-md border bg-muted/40 p-2.5">
                  <Sparkles className="h-3.5 w-3.5 mt-0.5 text-primary shrink-0" />
                  <div className="text-[11px] leading-relaxed">
                    <p className="text-foreground">
                      Step 1 will be auto-assigned to{' '}
                      <span className="font-semibold">
                        {defaultRolePreview.role?.name || 'Super Admin'}
                      </span>
                      {defaultRolePreview.matched ? ' (sector regulator)' : ' (default fallback)'}.
                    </p>
                    <p className="text-muted-foreground mt-0.5">
                      Default role assigned based on selected sector. You can change or add steps after creation.
                    </p>
                  </div>
                </div>
              )}
            </div>
            <div>
              <Label>Sub-Sector</Label>
              <Select
                value={newSubSectorId}
                onValueChange={(v) => {
                  setNewSubSectorId(v);
                  setNewCategoryId('none');
                  setNewServiceId('none');
                }}
              >
                <SelectTrigger><SelectValue placeholder="Any sub-sector" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Any sub-sector</SelectItem>
                  {(subSectors as any[])
                    .filter(ss => newSectorId === 'none' || ss.sector_id === newSectorId)
                    .map(ss => (
                      <SelectItem key={ss.id} value={ss.id}>{ss.name}</SelectItem>
                    ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Category</Label>
              <Select value={newCategoryId} onValueChange={setNewCategoryId}>
                <SelectTrigger><SelectValue placeholder="Any category" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Any category</SelectItem>
                  {(categories as any[])
                    .filter(c => newSectorId === 'none' || c.sector_id === newSectorId)
                    .filter(c => newSubSectorId === 'none' || c.sub_sector_id === newSubSectorId)
                    .map(c => (
                      <SelectItem key={c.id} value={c.id}>{c.name}</SelectItem>
                    ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Service</Label>
              <Select value={newServiceId} onValueChange={setNewServiceId}>
                <SelectTrigger><SelectValue placeholder="Any service" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Any service</SelectItem>
                  {(services as any[])
                    .filter(s => newSectorId === 'none' || s.sector_id === newSectorId)
                    .filter(s => newSubSectorId === 'none' || s.sub_sector_id === newSubSectorId)
                    .map(s => (
                      <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>
                    ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Template</Label>
              <Select value={seedFromTemplateId} onValueChange={setSeedFromTemplateId}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="blank">Smart default (sector regulator)</SelectItem>
                  {templates.map(t => (
                    <SelectItem key={t.id} value={t.id}>
                      {t.name} ({t.steps.length} step{t.steps.length === 1 ? '' : 's'})
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Description</Label>
              <Textarea value={newDesc} onChange={e => setNewDesc(e.target.value)} rows={2} />
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setCreateOpen(false)}>Cancel</Button>
            <Button onClick={handleCreate} disabled={createWorkflow.isPending || createWorkflowWithSteps.isPending || createDisabled || !managedReady || !!regulatorError || creationRegulators.length === 0}>
              {createWorkflow.isPending || createWorkflowWithSteps.isPending ? 'Creating...' : 'Create Workflow'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* Edit Workflow Dialog */}
      <Dialog open={editOpen} onOpenChange={setEditOpen}>
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle>Edit Workflow</DialogTitle>
            <DialogDescription>Update workflow metadata. Scope changes affect future routing.</DialogDescription>
          </DialogHeader>
          <div className="space-y-4">
            <div>
              <Label>Workflow Name <span className="text-destructive">*</span></Label>
              <Input value={editName} onChange={e => setEditName(e.target.value)} />
            </div>
            <div>
              <Label>Used For <span className="text-destructive">*</span></Label>
              <Select
                value={editEntityType || undefined}
                onValueChange={v => setEditEntityType(v as WorkflowEntityType)}
                disabled={visibleWorkflowTypes.length === 0}
              >
                <SelectTrigger><SelectValue placeholder="Select…" /></SelectTrigger>
                <SelectContent>
                  {visibleWorkflowTypes.map((t) => (
                    <SelectItem key={t.key} value={t.key}>{t.display_label}</SelectItem>
                  ))}
                  {editTarget && (!activeTypeKeys.has(editTarget.entity_type as WorkflowEntityType) || editTarget.entity_type === 'inspection') && (
                    <SelectItem value={editTarget.entity_type} disabled>
                      {getWorkflowTypeLabel(editTarget.entity_type, workflowTypeConfigs)} (legacy)
                    </SelectItem>
                  )}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Sector</Label>
              <Select
                value={editSectorId}
                onValueChange={(v) => {
                  setEditSectorId(v);
                  setEditSubSectorId('none');
                  setEditCategoryId('none');
                  setEditServiceId('none');
                }}
              >
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">All sectors</SelectItem>
                  {sectorsForRegulator(editTarget?.regulator_id).map(s => (
                    <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Sub-Sector</Label>
              <Select
                value={editSubSectorId}
                onValueChange={(v) => {
                  setEditSubSectorId(v);
                  setEditCategoryId('none');
                  setEditServiceId('none');
                }}
              >
                <SelectTrigger><SelectValue placeholder="Any sub-sector" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Any sub-sector</SelectItem>
                  {(subSectors as any[])
                    .filter(ss => editSectorId === 'none' || ss.sector_id === editSectorId)
                    .map(ss => (
                      <SelectItem key={ss.id} value={ss.id}>{ss.name}</SelectItem>
                    ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Category</Label>
              <Select value={editCategoryId} onValueChange={setEditCategoryId}>
                <SelectTrigger><SelectValue placeholder="Any category" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Any category</SelectItem>
                  {(categories as any[])
                    .filter(c => editSectorId === 'none' || c.sector_id === editSectorId)
                    .filter(c => editSubSectorId === 'none' || c.sub_sector_id === editSubSectorId)
                    .map(c => (
                      <SelectItem key={c.id} value={c.id}>{c.name}</SelectItem>
                    ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Service</Label>
              <Select value={editServiceId} onValueChange={setEditServiceId}>
                <SelectTrigger><SelectValue placeholder="Any service" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="none">Any service</SelectItem>
                  {(services as any[])
                    .filter(s => editSectorId === 'none' || s.sector_id === editSectorId)
                    .filter(s => editSubSectorId === 'none' || s.sub_sector_id === editSubSectorId)
                    .map(s => (
                      <SelectItem key={s.id} value={s.id}>{s.name}</SelectItem>
                    ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Description</Label>
              <Textarea value={editDesc} onChange={e => setEditDesc(e.target.value)} rows={2} />
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setEditOpen(false)}>Cancel</Button>
            <Button onClick={handleEditSave} disabled={updateWorkflow.isPending || !canConfigWorkflows}>
              {updateWorkflow.isPending ? 'Saving…' : 'Save Changes'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* Templates Dialog */}

      <Dialog open={templatesOpen} onOpenChange={setTemplatesOpen}>
        <DialogContent className="max-w-2xl">
          <DialogHeader>
            <DialogTitle>Workflow Templates</DialogTitle>
            <DialogDescription>
              Reuse common approval flows. Pick one when creating a new workflow.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-2 max-h-[60vh] overflow-y-auto">
            {templates.length === 0 ? (
              <div className="text-center py-10 text-sm text-muted-foreground">
                No templates yet. Open a workflow and click <strong>Save as Template</strong>.
              </div>
            ) : (
              templates.map(t => (
                <div key={t.id} className="border rounded-lg p-3">
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <p className="font-medium text-sm">{t.name}</p>
                      {t.description && (
                        <p className="text-xs text-muted-foreground mt-0.5 line-clamp-2">{t.description}</p>
                      )}
                      <div className="flex items-center gap-1 mt-2 flex-wrap">
                        <Badge variant="outline" className="text-[10px]">
                          {getWorkflowTypeLabel(t.entity_type, workflowTypeConfigs)}
                        </Badge>
                        {t.steps.map((s, i) => (
                          <Badge key={i} variant="secondary" className="text-[10px]">
                            {i + 1}. {roleLabel(s.approver_role)}
                          </Badge>
                        ))}
                      </div>
                    </div>
                    {canConfigWorkflows && (
                      <Button
                        variant="ghost"
                        size="icon"
                        className="h-7 w-7 text-destructive shrink-0"
                        onClick={() => handleDeleteTemplate(t)}
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </Button>
                    )}
                  </div>
                </div>
              ))
            )}
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setTemplatesOpen(false)}>Close</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </DashboardLayout>
  );
}

// ─── Timeline Builder (request → steps → final approval) ───

interface TimelineBuilderProps {
  steps: WorkflowStep[];
  dynamicRoles: { id: string; name: string; system_role: string }[];
  roleLabel: (sysRole: string) => string;
  stepRoleLabel: (step: { approver_role: string; approver_role_id?: string | null }) => string;
  isEditing: boolean;
  onUpdate: (id: string, updates: Partial<WorkflowStep>) => Promise<void> | void;
  onDelete: (id: string) => void;
  onMove: (idx: number, dir: -1 | 1) => void;
  onAdd: () => void;
  /** Forwarded to StepCard / StepActionsEditor for entity-aware notification defaults. */
  entityType?: string;
}

function TimelineBuilder({ steps, dynamicRoles, roleLabel, stepRoleLabel, isEditing, onUpdate, onDelete, onMove, onAdd, entityType }: TimelineBuilderProps) {
  // Validation: detect duplicate consecutive roles (by role id when available, else system role)
  const duplicateIdx = useMemo(() => {
    const key = (s: WorkflowStep) => s.approver_role_id || `sys:${s.approver_role}`;
    for (let i = 1; i < steps.length; i++) {
      if (key(steps[i]) === key(steps[i - 1])) return i;
    }
    return -1;
  }, [steps]);

  return (
    <div className="space-y-1">
      {/* Start node */}
      <TimelineNode
        icon={<FileInput className="h-4 w-4" />}
        title="Request Submitted"
        subtitle="The journey begins here"
        tone="muted"
      />

      {steps.length === 0 ? (
        <>
          <Connector />
          <div className="border-2 border-dashed rounded-lg p-6 text-center">
            <Sparkles className="h-8 w-8 mx-auto text-muted-foreground/40 mb-2" />
            <p className="text-sm text-muted-foreground mb-3">
              {isEditing ? 'No steps yet — add your first approver' : 'No steps configured. Click "Edit Steps" to add one.'}
            </p>
            {isEditing && (
              <Button data-rbac="workflow_management.edit" variant="outline" size="sm" onClick={onAdd}>
                <Plus className="h-3.5 w-3.5 mr-1" /> Add Step 1
              </Button>
            )}
          </div>
        </>
      ) : (
        steps.map((step, idx) => (
          <div key={step.id}>
            <Connector />
            <StepCard
              step={step}
              index={idx}
              total={steps.length}
              siblingSteps={steps}
              dynamicRoles={dynamicRoles}
              roleLabel={roleLabel}
              stepRoleLabel={stepRoleLabel}
              isDuplicate={idx === duplicateIdx}
              isEditing={isEditing}
              onUpdate={onUpdate}
              onDelete={onDelete}
              onMove={onMove}
              entityType={entityType}
            />
          </div>
        ))
      )}

      {steps.length > 0 && (
        <>
          {isEditing && (
            <div className="flex justify-center py-1">
              <Button data-rbac="workflow_management.edit" variant="ghost" size="sm" onClick={onAdd} className="text-xs h-7">
                <Plus className="h-3 w-3 mr-1" /> Add another step
              </Button>
            </div>
          )}
          <Connector />
          <TimelineNode
            icon={<CheckCircle2 className="h-4 w-4" />}
            title="Final Approval"
            subtitle="Request is approved and completed"
            tone="primary"
          />
        </>
      )}
    </div>
  );
}

function Connector() {
  return (
    <div className="flex justify-center">
      <div className="h-6 w-0.5 bg-border" />
    </div>
  );
}

function TimelineNode({
  icon, title, subtitle, tone,
}: { icon: React.ReactNode; title: string; subtitle?: string; tone: 'muted' | 'primary' }) {
  const cls = tone === 'primary'
    ? 'bg-primary/5 border-primary/30 text-primary'
    : 'bg-muted/40 border-border text-foreground';
  return (
    <div className={`flex items-center gap-3 rounded-lg border-2 px-4 py-3 ${cls}`}>
      <div className={tone === 'primary' ? 'text-primary' : 'text-muted-foreground'}>
        {icon}
      </div>
      <div>
        <p className="text-sm font-semibold">{title}</p>
        {subtitle && <p className="text-xs text-muted-foreground">{subtitle}</p>}
      </div>
    </div>
  );
}

// ─── Step Card ───

interface StepCardProps {
  step: WorkflowStep;
  index: number;
  total: number;
  /** Other steps in this workflow (used for next-step routing pickers). */
  siblingSteps: WorkflowStep[];
  dynamicRoles: { id: string; name: string; system_role: string }[];
  roleLabel: (sysRole: string) => string;
  stepRoleLabel: (step: { approver_role: string; approver_role_id?: string | null }) => string;
  isDuplicate: boolean;
  isEditing: boolean;
  onUpdate: (id: string, updates: Partial<WorkflowStep>) => Promise<void> | void;
  onDelete: (id: string) => void;
  onMove: (idx: number, dir: -1 | 1) => void;
  /** Workflow entity_type — drives entity-aware default event keys in the notifications editor. */
  entityType?: string;
}

function StepCard({ step, index, total, siblingSteps, dynamicRoles, roleLabel, stepRoleLabel, isDuplicate, isEditing, onUpdate, onDelete, onMove, entityType }: StepCardProps) {
  const [roleSearch, setRoleSearch] = useState('');
  const [pickerOpen, setPickerOpen] = useState(false);
  // Optimistic local override so the selected highlight + badge update
  // immediately on click, before the backend round-trip completes.
  const [localRoleId, setLocalRoleId] = useState<string | null>(step.approver_role_id ?? null);
  const [savingRoleId, setSavingRoleId] = useState<string | null>(null);

  // ── Local draft state for editable fields ──
  // Bind inputs to local drafts so typing is instant and never waits for
  // a Supabase round-trip. Persist on blur (name + sla) and immediately
  // for checkboxes (which don't suffer keystroke latency). Drafts re-sync
  // from server when the step id changes or when the field is not focused.
  const [nameDraft, setNameDraft] = useState<string>(step.name ?? '');
  const [slaDraft, setSlaDraft] = useState<string>(
    Number.isFinite(step.sla_hours as number) ? String(step.sla_hours) : '48',
  );
  const [slaError, setSlaError] = useState<string | null>(null);
  const [nameFocused, setNameFocused] = useState(false);
  const [slaFocused, setSlaFocused] = useState(false);
  const { data: configuredActions = [] } = useStepActions(step.id);

  const [orderDraft, setOrderDraft] = useState<string>(String(step.step_order));
  const [orderFocused, setOrderFocused] = useState(false);
  const [orderError, setOrderError] = useState<string | null>(null);

  useEffect(() => {
    if (!orderFocused) {
      setOrderDraft(String(step.step_order));
      setOrderError(null);
    }
  }, [step.id, step.step_order, orderFocused]);

  const duplicateStepOrder = useMemo(() => {
    const parsed = parseInt(orderDraft, 10);
    if (!Number.isFinite(parsed)) return false;
    return siblingSteps.some(s => s.id !== step.id && s.step_order === parsed);
  }, [orderDraft, siblingSteps, step.id]);

  const commitStepOrder = () => {
    setOrderFocused(false);
    const parsed = parseInt(orderDraft, 10);
    if (!Number.isFinite(parsed) || parsed <= 0) {
      setOrderError('Must be a positive number');
      return;
    }
    if (siblingSteps.some(s => s.id !== step.id && s.step_order === parsed)) {
      setOrderError(`Duplicate — step ${parsed} already exists`);
      return;
    }
    setOrderError(null);
    if (parsed === step.step_order) return;
    Promise.resolve(onUpdate(step.id, { step_order: parsed } as any)).catch((e: any) =>
      toast.error(e?.message || 'Failed to update step order'),
    );
  };

  useEffect(() => {
    if (!nameFocused) setNameDraft(step.name ?? '');
  }, [step.id, step.name, nameFocused]);

  useEffect(() => {
    if (!slaFocused) {
      setSlaDraft(Number.isFinite(step.sla_hours as number) ? String(step.sla_hours) : '48');
      setSlaError(null);
    }
  }, [step.id, step.sla_hours, slaFocused]);


  // Re-sync when the server-side step prop changes (e.g. after refetch or
  // when switching workflows).
  useEffect(() => {
    setLocalRoleId(step.approver_role_id ?? null);
  }, [step.id, step.approver_role_id]);

  const effectiveRoleId = localRoleId ?? step.approver_role_id ?? null;
  const effectiveRole = effectiveRoleId
    ? dynamicRoles.find(r => r.id === effectiveRoleId)
    : dynamicRoles.find(r => r.system_role === step.approver_role);
  const roleExists = !!effectiveRole;
  const displayStepForBadge = {
    approver_role: effectiveRole?.system_role || step.approver_role,
    approver_role_id: effectiveRoleId,
  };

  const filteredRoles = useMemo(
    () => dynamicRoles.filter(r => r.name.toLowerCase().includes(roleSearch.toLowerCase())),
    [dynamicRoles, roleSearch]
  );

  // Close the inline role picker as soon as edit mode is exited.
  useEffect(() => {
    if (!isEditing) {
      setPickerOpen(false);
      setRoleSearch('');
    }
  }, [isEditing]);

  const handleRoleSelect = async (r: { id: string; name: string; system_role: string | null }) => {
    const previous = localRoleId;
    setLocalRoleId(r.id);
    setSavingRoleId(r.id);
    const safeApproverRole =
      (r.system_role && String(r.system_role).trim()) ||
      (step.approver_role && String(step.approver_role).trim()) ||
      'licensing_officer';
    try {
      const existingRoleIds = Array.isArray(step.approver_config?.role_ids)
        ? step.approver_config.role_ids.filter((id): id is string => typeof id === 'string' && id.length > 0)
        : [];
      await Promise.resolve(
        onUpdate(step.id, {
          approver_role: safeApproverRole as any,
          approver_role_id: r.id,
          approver_config: {
            ...(step.approver_config ?? {}),
            role_ids: [r.id, ...existingRoleIds.filter(id => id !== r.id)],
          },
        } as any),
      );
      setPickerOpen(false);
      setRoleSearch('');
    } catch (err: any) {
      setLocalRoleId(previous);
      toast.error(err?.message || 'Failed to update role');
    } finally {
      setSavingRoleId(null);
    }
  };

  // Single source of truth: the read-only summary shows exactly the actions the
  // editor manages (enabled rows in approval_step_actions), never the legacy
  // `allowed_actions` array — which is now a server-maintained runtime mirror.
  const allowedActions = useMemo(
    () =>
      configuredActions
        .filter(a => a.is_enabled)
        .map(a => a.action_type as WorkflowActionType),
    [configuredActions],
  );


  const commitName = () => {
    setNameFocused(false);
    const next = nameDraft.trim();
    if (next === (step.name ?? '').trim()) return;
    if (!next) {
      // The server refuses a blank step name; say so plainly and keep the saved name.
      toast.error('Step name is required');
      setNameDraft(step.name ?? '');
      return;
    }
    Promise.resolve(onUpdate(step.id, { name: next } as any)).catch((e: any) =>
      toast.error(e?.message || 'Failed to update step name'),
    );
  };

  const commitSla = () => {
    setSlaFocused(false);
    if (slaDraft === '') {
      setSlaError('Required');
      return;
    }
    const parsed = parseInt(slaDraft, 10);
    if (!Number.isFinite(parsed) || parsed <= 0) {
      setSlaError('Must be a positive number');
      return;
    }
    const MAX = 24 * 365;
    if (parsed > MAX) {
      setSlaError(`Max ${MAX}`);
      return;
    }
    setSlaError(null);
    if (parsed === step.sla_hours) return;
    Promise.resolve(onUpdate(step.id, { sla_hours: parsed } as any)).catch((e: any) =>
      toast.error(e?.message || 'Failed to update due-within'),
    );
  };

  // `allowed_actions` is no longer edited from the browser — it is maintained
  // server-side by approval_step_action_save / _delete so the runtime gate can
  // never drift from the per-action configuration.






  return (
    <div className="border-2 rounded-lg bg-card p-4 hover:border-primary/40 transition-colors">
      {/* Header: step number + name + reorder/delete */}
      <div className="flex items-center gap-3 mb-3">
        <div className="flex items-center justify-center h-8 w-8 rounded-full bg-primary text-primary-foreground text-xs font-bold shrink-0">
          {index + 1}
        </div>
        {isEditing ? (
          <Input
            className="h-9 text-sm font-medium flex-1 border-none shadow-none focus-visible:ring-1 px-2"
            value={nameDraft}
            onChange={e => setNameDraft(e.target.value)}
            onFocus={() => setNameFocused(true)}
            onBlur={commitName}
            onKeyDown={(e) => {
              if (e.key === 'Enter') { e.preventDefault(); (e.currentTarget as HTMLInputElement).blur(); }
              if (e.key === 'Escape') { setNameDraft(step.name ?? ''); setNameFocused(false); (e.currentTarget as HTMLInputElement).blur(); }
            }}
            placeholder={`Step ${index + 1}`}
            aria-label={`Step ${index + 1} name`}
          />
        ) : (
          <div
            className="h-9 text-sm font-medium flex-1 px-2 flex items-center gap-2 text-foreground truncate"
            data-testid={`step-name-readonly-${index}`}
          >
            <span className="truncate">{step.name || `Step ${index + 1}`}</span>
            {(step as any).require_digital_signature && (
              <Badge variant="outline" className="text-[10px] shrink-0" title="Approvers on this step must sign at runtime">
                Signature required
              </Badge>
            )}
          </div>
        )}
        {isEditing && (
          <div className="flex items-center gap-0.5 shrink-0">
            <Button
              variant="ghost" size="icon" className="h-7 w-7"
              disabled={index === 0}
              onClick={() => onMove(index, -1)}
              title="Move up"
              aria-label={`Move step ${index + 1} up`}
            >
              <ChevronUp className="h-3.5 w-3.5" />
            </Button>
            <Button
              variant="ghost" size="icon" className="h-7 w-7"
              disabled={index === total - 1}
              onClick={() => onMove(index, 1)}
              title="Move down"
              aria-label={`Move step ${index + 1} down`}
            >
              <ChevronDown className="h-3.5 w-3.5" />
            </Button>
            <Button
              variant="ghost" size="icon" className="h-7 w-7 text-destructive"
              onClick={() => onDelete(step.id)}
              title="Remove step"
              aria-label={`Remove step ${index + 1}`}
            >
              <Trash2 className="h-3.5 w-3.5" />
            </Button>
          </div>
        )}
      </div>

      {/* Approver configuration — role-based OR specific users */}
      <div className="pl-11 space-y-3">
        <ApproverConfigEditor
          step={step}
          dynamicRoles={dynamicRoles}
          isEditing={isEditing}
          onUpdate={onUpdate}
        />

        {step.approver_type !== 'specific_users' && !roleExists && (
          <p className="text-xs text-destructive">
            ⚠ Selected role no longer exists. Please pick another role.
          </p>
        )}

        {step.approver_type !== 'specific_users' && isDuplicate && (
          <p className="text-xs text-warning">
            ⚠ Same role as the previous step. Consider merging or changing one.
          </p>
        )}

        {/* In view mode show SLA + allowed actions as read-only summary. */}
        {!isEditing ? (
          <div className="rounded-md border bg-muted/20 p-3 space-y-2">
            <div className="flex items-center gap-2 text-xs text-muted-foreground">
              <span className="font-medium text-foreground">SLA hours:</span>
              <span>{Number.isFinite(step.sla_hours as number) ? `${step.sla_hours} hours` : '48 hours'}</span>
              {step.auto_approve_on_timeout && (
                <Badge variant="outline" className="text-[10px]">Auto-approve on timeout</Badge>
              )}
            </div>
            <div className="flex items-start gap-2 text-xs">
              <span className="font-medium text-foreground mt-0.5">Allowed actions:</span>
              <div className="flex flex-wrap gap-1">
                {allowedActions.length === 0 ? (
                  <span className="text-muted-foreground">None</span>
                ) : allowedActions.map(a => (
                  <Badge key={a} variant="outline" className="text-[10px]">{ACTION_LABELS[a]}</Badge>
                ))}
              </div>
            </div>
          </div>
        ) : (
          <div className="rounded-md border bg-muted/30 p-3 space-y-4" data-testid={`step-edit-controls-${index}`}>
            {/* Step order */}
            <div className="flex items-center gap-2 flex-wrap">
              <Label className="text-xs text-muted-foreground min-w-[90px]" htmlFor={`step-order-${step.id}`}>Step Order</Label>
              <Input
                id={`step-order-${step.id}`}
                type="number"
                inputMode="numeric"
                min={1}
                className="h-8 w-20 text-xs"
                value={orderDraft}
                onFocus={() => setOrderFocused(true)}
                onChange={e => {
                  setOrderDraft(e.target.value);
                  if (orderError) setOrderError(null);
                }}
                onBlur={commitStepOrder}
                onKeyDown={(e) => {
                  if (e.key === 'Enter') { e.preventDefault(); (e.currentTarget as HTMLInputElement).blur(); }
                }}
                aria-label={`Step ${index + 1} order`}
                aria-invalid={!!orderError || duplicateStepOrder}
              />
              {(orderError || duplicateStepOrder) && (
                <span className="text-[11px] text-destructive" data-testid={`step-order-error-${index}`}>
                  {orderError || `Duplicate — step ${orderDraft} already exists`}
                </span>
              )}
            </div>

            {/* SLA controls */}
            <div className="flex items-center gap-2 flex-wrap">
              <Label className="text-xs text-muted-foreground min-w-[90px]" htmlFor={`sla-${step.id}`}>SLA hours</Label>
              <Input
                id={`sla-${step.id}`}
                type="number"
                inputMode="numeric"
                min={1}
                max={24 * 365}
                step={1}
                className="h-8 w-24 text-xs"
                value={slaDraft}
                onFocus={() => setSlaFocused(true)}
                onKeyDown={(e) => {
                  // Reject negative sign, plus, exponent and decimal — integer-only SLA
                  if (['-', '+', 'e', 'E', '.', ','].includes(e.key)) {
                    e.preventDefault();
                    return;
                  }
                  if (e.key === 'Enter') { e.preventDefault(); (e.currentTarget as HTMLInputElement).blur(); }
                }}
                onPaste={(e) => {
                  const text = e.clipboardData.getData('text');
                  const cleaned = text.replace(/[^0-9]/g, '');
                  if (cleaned !== text) {
                    e.preventDefault();
                    setSlaDraft(cleaned);
                    if (slaError) setSlaError(null);
                  }
                }}
                onChange={e => {
                  // Allow only empty string or positive integer digits
                  const raw = e.target.value;
                  const cleaned = raw.replace(/[^0-9]/g, '');
                  setSlaDraft(cleaned);
                  if (slaError) setSlaError(null);
                }}
                onBlur={commitSla}
                aria-label={`Step ${index + 1} SLA hours`}
                aria-invalid={!!slaError}
              />
              <span className="text-xs text-muted-foreground">hours</span>
              {slaError && (
                <span className="text-[11px] text-destructive">{slaError}</span>
              )}
            </div>

            {/* Extended SLA configuration */}
            <SlaExtendedConfig step={step} dynamicRoles={dynamicRoles} onUpdate={onUpdate} />

            {/* Auto-approve on timeout */}
            <div className="flex items-start gap-3">
              <Switch
                id={`auto-approve-${step.id}`}
                checked={!!step.auto_approve_on_timeout}
                onCheckedChange={(v) => {
                  Promise.resolve(onUpdate(step.id, { auto_approve_on_timeout: !!v } as any)).catch((e: any) =>
                    toast.error(e?.message || 'Failed to update auto-approve setting'),
                  );
                }}
                aria-label="Auto-approve on timeout"
              />
              <div className="flex-1">
                <Label htmlFor={`auto-approve-${step.id}`} className="text-xs cursor-pointer">
                  Auto-approve on timeout
                </Label>
                <p className="text-[10px] text-muted-foreground">
                  Saved as step config. Background processor for automatic approval is not yet active —
                  setting is preserved for future runtime support.
                </p>
              </div>
            </div>

            {/* Require digital signature on this step */}
            <div className="flex items-start gap-3">
              <Switch
                id={`require-sig-${step.id}`}
                checked={!!(step as any).require_digital_signature}
                onCheckedChange={(v) => {
                  Promise.resolve(onUpdate(step.id, { require_digital_signature: !!v } as any)).catch((e: any) =>
                    toast.error(e?.message || 'Failed to update signature setting'),
                  );
                }}
                aria-label="Require digital signature on this step"
              />
              <div className="flex-1">
                <Label htmlFor={`require-sig-${step.id}`} className="text-xs cursor-pointer">
                  Require digital signature on this step
                </Label>
                <p className="text-[10px] text-muted-foreground">
                  When ON, every approver action on this step must be signed at runtime. Per-action overrides still apply.
                </p>
              </div>
            </div>

            {/* Legal/Compliance Review stage */}
            <div className="flex items-start gap-3">
              <Switch
                id={`legal-stage-${step.id}`}
                checked={!!step.is_legal_compliance_stage}
                onCheckedChange={(v) => {
                  Promise.resolve(onUpdate(step.id, { is_legal_compliance_stage: !!v } as any)).catch((e: any) =>
                    toast.error(e?.message || 'Failed to update legal/compliance setting'),
                  );
                }}
                aria-label="Mark step as Legal/Compliance Review"
              />
              <div className="flex-1">
                <Label htmlFor={`legal-stage-${step.id}`} className="text-xs cursor-pointer">
                  Legal/Compliance Review stage
                </Label>
                <p className="text-[10px] text-muted-foreground">
                  Only users with the Legal/Compliance role can act on this step. Reviewers can record restricted legal notes visible to downstream approvers.
                </p>
              </div>
            </div>


            <StepEntryNotificationsEditor stepId={step.id} />

            {/* Per-action editor (replaces legacy allowed_actions checkboxes) */}
            <StepActionsEditor step={step} siblingSteps={siblingSteps} entityType={entityType} />
          </div>
        )}

      </div>
    </div>
  );
}

// ─── Extended SLA Config (pause/warning/escalation/templates) ───
function SlaExtendedConfig({
  step,
  dynamicRoles,
  onUpdate,
}: {
  step: WorkflowStep;
  dynamicRoles: { id: string; name: string; system_role: string }[];
  onUpdate: (id: string, updates: Partial<WorkflowStep>) => Promise<void> | void;
}) {
  const { data: templates = [] } = useNotificationTemplates();
  const emailTemplateOptions = useMemo(
    () => templates.filter(t => t.channel === 'email'),
    [templates],
  );


  const [warningDraft, setWarningDraft] = useState<string>(
    step.sla_warning_threshold_percent != null ? String(step.sla_warning_threshold_percent) : '80',
  );
  const [escHoursDraft, setEscHoursDraft] = useState<string>(
    step.escalation_after_hours != null ? String(step.escalation_after_hours) : '',
  );

  useEffect(() => {
    setWarningDraft(step.sla_warning_threshold_percent != null ? String(step.sla_warning_threshold_percent) : '80');
  }, [step.id, step.sla_warning_threshold_percent]);
  useEffect(() => {
    setEscHoursDraft(step.escalation_after_hours != null ? String(step.escalation_after_hours) : '');
  }, [step.id, step.escalation_after_hours]);

  const safeUpdate = (updates: Partial<WorkflowStep>) =>
    Promise.resolve(onUpdate(step.id, updates)).catch((e: any) =>
      toast.error(e?.message || 'Failed to update SLA setting'),
    );

  const commitWarning = () => {
    const cleaned = warningDraft.replace(/[^0-9]/g, '');
    if (cleaned === '') {
      safeUpdate({ sla_warning_threshold_percent: null } as any);
      return;
    }
    const n = parseInt(cleaned, 10);
    if (!Number.isFinite(n) || n < 1 || n > 100) {
      toast.error('Warning threshold must be between 1 and 100');
      setWarningDraft(step.sla_warning_threshold_percent != null ? String(step.sla_warning_threshold_percent) : '80');
      return;
    }
    if (n === step.sla_warning_threshold_percent) return;
    safeUpdate({ sla_warning_threshold_percent: n } as any);
  };

  const commitEscHours = () => {
    const cleaned = escHoursDraft.replace(/[^0-9]/g, '');
    if (cleaned === '') {
      if (step.escalation_after_hours == null) return;
      safeUpdate({ escalation_after_hours: null } as any);
      return;
    }
    const n = parseInt(cleaned, 10);
    if (!Number.isFinite(n) || n < 1) return;
    if (n === step.escalation_after_hours) return;
    safeUpdate({ escalation_after_hours: n } as any);
  };

  return (
    <div className="space-y-3 rounded-md border bg-background/60 p-3">
      <p className="text-[11px] font-semibold uppercase tracking-wide text-muted-foreground">
        SLA Pause, Warning & Escalation
      </p>

      {/* Pause on RFI */}
      <div className="flex items-start gap-3">
        <Switch
          id={`sla-pause-${step.id}`}
          checked={!!step.sla_pause_on_rfi}
          onCheckedChange={v => safeUpdate({ sla_pause_on_rfi: !!v } as any)}
          aria-label="Pause SLA while waiting for applicant response"
        />
        <div className="flex-1">
          <Label htmlFor={`sla-pause-${step.id}`} className="text-xs cursor-pointer">
            Pause SLA while waiting for applicant response (RFI)
          </Label>
          <p className="text-[10px] text-muted-foreground">
            SLA timer pauses when this step requests more info / resubmission, and resumes when the applicant replies.
          </p>
        </div>
      </div>

      {/* Warning threshold */}
      <div className="flex items-center gap-2 flex-wrap">
        <Label className="text-xs text-muted-foreground min-w-[140px]" htmlFor={`sla-warn-${step.id}`}>
          Warning threshold
        </Label>
        <Input
          id={`sla-warn-${step.id}`}
          type="number"
          inputMode="numeric"
          min={1}
          max={100}
          step={1}
          className="h-8 w-20 text-xs"
          value={warningDraft}
          onChange={e => setWarningDraft(e.target.value.replace(/[^0-9]/g, ''))}
          onBlur={commitWarning}
          onKeyDown={e => { if (e.key === 'Enter') (e.currentTarget as HTMLInputElement).blur(); }}
        />
        <span className="text-xs text-muted-foreground">% of SLA elapsed</span>
      </div>

      {/* Escalation after hours */}
      <div className="flex items-center gap-2 flex-wrap">
        <Label className="text-xs text-muted-foreground min-w-[140px]" htmlFor={`sla-esc-hrs-${step.id}`}>
          Escalate after
        </Label>
        <Input
          id={`sla-esc-hrs-${step.id}`}
          type="number"
          inputMode="numeric"
          min={1}
          step={1}
          className="h-8 w-24 text-xs"
          value={escHoursDraft}
          placeholder="e.g. 24"
          onChange={e => setEscHoursDraft(e.target.value.replace(/[^0-9]/g, ''))}
          onBlur={commitEscHours}
          onKeyDown={e => { if (e.key === 'Enter') (e.currentTarget as HTMLInputElement).blur(); }}
        />
        <span className="text-xs text-muted-foreground">hours past SLA</span>
      </div>

      {/* Escalation recipient */}
      <div className="flex items-center gap-2 flex-wrap">
        <Label className="text-xs text-muted-foreground min-w-[140px]">Escalation recipient</Label>
        <Select
          value={step.escalation_role ?? 'none'}
          onValueChange={v => safeUpdate({ escalation_role: v === 'none' ? null : v } as any)}
        >
          <SelectTrigger className="h-8 w-[240px] text-xs">
            <SelectValue placeholder="Choose role to notify on breach" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="none" className="text-xs">— none —</SelectItem>
            {dynamicRoles.map(r => (
              <SelectItem key={r.id} value={r.id} className="text-xs">{r.name}</SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>

      {/* SLA Warning template */}
      <div className="flex items-center gap-2 flex-wrap">
        <Label className="text-xs text-muted-foreground min-w-[140px]">SLA warning template</Label>
        <Select
          value={step.sla_warning_template_id ?? 'none'}
          onValueChange={v => safeUpdate({ sla_warning_template_id: v === 'none' ? null : v } as any)}
        >
          <SelectTrigger className="h-8 w-[240px] text-xs">
            <SelectValue placeholder="Choose template" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="none" className="text-xs">— use default —</SelectItem>
            {emailTemplateOptions.map(t => (
              <SelectItem key={t.id} value={t.id} className="text-xs">{t.name}</SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>

      {/* SLA Breach template */}
      <div className="flex items-center gap-2 flex-wrap">
        <Label className="text-xs text-muted-foreground min-w-[140px]">SLA breach template</Label>
        <Select
          value={step.sla_breach_template_id ?? 'none'}
          onValueChange={v => safeUpdate({ sla_breach_template_id: v === 'none' ? null : v } as any)}
        >
          <SelectTrigger className="h-8 w-[240px] text-xs">
            <SelectValue placeholder="Choose template" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="none" className="text-xs">— use default —</SelectItem>
            {emailTemplateOptions.map(t => (
              <SelectItem key={t.id} value={t.id} className="text-xs">{t.name}</SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>

      <p className="text-[10px] text-muted-foreground">
        Pick the email template for each SLA event. The matching in-app notification is sent automatically using the same event key.
        Warning fires at the threshold % of SLA elapsed; breach fires when SLA is exceeded (and again after escalation hours if a recipient is set).
      </p>
    </div>
  );
}


