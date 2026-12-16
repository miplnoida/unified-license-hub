import { applicantStatusLabel, staffStatusLabel } from '@/lib/applicantApplicationStage';
import { applicantApplicationActions, applicantCompletionLabel, applicationHasBeenSubmitted } from '@/lib/applicantApplicationActions';
import { useApplicationActionStates } from '@/hooks/useApplicationActionStates';
import { requireApplicationAction } from '@/lib/applicationActionPolicy';
import { isWithdrawalEligibleStatus } from '@/components/applications/ApplicationWithdrawalPanel';
import Swal from 'sweetalert2';
import { formatRecordMoney } from '@/lib/money';
import { useState, useEffect, useMemo, Fragment } from 'react';
import { isPostLicenseApplicationRow } from '@/lib/applicationCategory';
import { fetchAllListPages, attachRequestKinds, sectorParamForAudience } from '@/lib/applicantApplicationList';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Input } from '@/components/ui/input';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Tabs, TabsList, TabsTrigger, TabsContent } from '@/components/ui/tabs';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { StatCard } from '@/components/dashboard/StatCard';
import { PaymentVerificationDialog } from '@/components/applications/PaymentVerificationDialog';
import { paymentStatusText } from '@/lib/paymentStatusDisplay';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { canUsePostLicenceServices } from '@/lib/postLicenceAccess';
import { usePpoc } from '@/contexts/PpocContext';
import { useActiveSector } from '@/contexts/ActiveSectorContext';
import { useEffectivePortalContext } from '@/hooks/useEffectivePortalContext';
import { APPLICATION_STATUS_LABELS, ApplicationStatus, INTERNAL_ROLES } from '@/types/platform';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { PlusCircle, Search, Eye, ArrowRight, Loader2, FileText, CheckCircle, Clock, AlertTriangle, ChevronLeft, ChevronRight, Download, ChevronDown, ChevronUp, MessageSquare, Pencil, Ban, Layers, GitBranch, GitCompareArrows, X, Shield, Gavel } from 'lucide-react';
import { RowActionsMenu } from '@/components/common/RowActionsMenu';
import { LicenseStatusBadge, licencePlaceholderLabel } from '@/lib/licenseStatusBadge';
import { toast } from 'sonner';
import { Checkbox } from '@/components/ui/checkbox';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription, DialogFooter } from '@/components/ui/dialog';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from '@/components/ui/dropdown-menu';
import { SubmissionCompareDialog } from '@/components/form-builder/SubmissionCompareDialog';
import { buildCsv, exportNeedsStaffPermission } from '@/lib/applicationsExport';
import { logExport } from '@/lib/complianceAudit';
import type { ApplicationQueueSlaBucket, ApplicationQueueStatusGroup } from '@/lib/applicationQueueFilters';
import { useWorkflowSlaInstances } from '@/hooks/useWorkflowSlaInstances';
import { useWorkflowTotalSla } from '@/hooks/useWorkflowTotalSla';
import { TotalSlaBadge } from '@/components/workflows/TotalSlaBadge';
import { SlaStatusBadge } from '@/components/workflows/SlaIndicator';
import { computeWorkflowSLA, type SlaStatus } from '@/hooks/useWorkflowSLA';
import { authorizedExport } from '@/lib/rbac/authorizedExport';
import { formatDateTime } from '@/lib/datetime';

const statusBadgeVariant = (s: string) => {
  switch (s) {
    case 'approved': return 'approved';
    case 'rejected': return 'rejected';
    case 'submitted': return 'submitted';
    case 'in_progress': return 'under-review';
    case 'resubmission_requested': return 'returned';
    case 'query_raised': return 'returned';
    case 'info_requested': return 'returned';
    case 'cancelled': return 'destructive';
    default: return 'draft';
  }
};

const licenseTypeBadgeVariant = (t: string) => {
  if (t.toLowerCase().includes('pre')) return 'submitted';
  if (t.toLowerCase().includes('post')) return 'approved';
  return 'secondary';
};

const paymentBadgeVariant = (s: string) => {
  switch ((s || '').toLowerCase()) {
    case 'success':
    case 'completed':
    case 'paid':
      return 'approved';
    case 'pending':
    case 'processing':
    case 'initiated':
      return 'pending';
    case 'pending_verification':
      return 'pending';
    case 'failed':
      return 'rejected';
    default:
      return 'draft';
  }
};

const paymentStatusLabel = (s: string) => {
  switch ((s || '').toLowerCase()) {
    case 'success':
    case 'completed':
    case 'paid':
      return 'Paid';
    case 'pending':
    case 'processing':
    case 'initiated':
      return 'Pending';
    case 'pending_verification':
      return 'Awaiting verification';
    case 'failed':
      return 'Failed';
    default:
      return s ? paymentStatusText(s) : '—';
  }
};

interface Application {
  id: string;
  application_number: string;
  applicant_id: string;
  /** Embedded by RPC — applicant display name (profiles or pre_license_users) */
  applicant_name?: string;
  /** Embedded by RPC */
  applicant_email?: string;
  license_type: string;
  status: ApplicationStatus;
  data: Record<string, any>;
  submitted_at: string | null;
  created_at: string;
  form_version_id?: string | null;
  sector_id?: string | null;
  resolved_sector_id?: string | null;
  sub_sector_id?: string | null;
  category_id?: string | null;
  service_id?: string | null;
  /** Embedded by RPC */
  sector_name?: string | null;
  sub_sector_name?: string | null;
  category_name?: string | null;
  service_name?: string | null;
  /** Embedded payment summary resolved from payments, preferring successful rows over stale pending ones */
  payment?: PaymentInfo | null;
  /** Number of approval_actions for this app — full list lazy-loaded on expand */
  action_count?: number;
}

interface FormVersionRow {
  id: string;
  template_id: string;
  version: number;
  semantic_version: string | null;
  status: string;
  effective_from: string | null;
  effective_until: string | null;
  published_at: string | null;
}

interface FormTemplateRow {
  id: string;
  name: string;
}

interface ActionEvent {
  id: string;
  application_id: string;
  action: string;
  comments: string | null;
  actor_id: string;
  created_at: string;
  actor_email?: string;
  actor_name?: string;
}

interface PaymentInfo {
  id?: string;
  application_id?: string;
  amount: number;
  status: string;
  currency: string;
  payment_method?: string;
  transaction_ref?: string;
  created_at?: string;
  paid_at?: string;
}

type SearchMode = 'contains' | 'starts_with' | 'exact';

type GroupByField = 'license_type' | 'sector' | 'sub_sector';

const GROUP_BY_OPTIONS: { value: GroupByField; label: string }[] = [
  { value: 'license_type', label: 'License Type' },
  { value: 'sector', label: 'Sector' },
  { value: 'sub_sector', label: 'Sub-Sector' },
];

const TAB_STATUS_MAP: Record<string, ApplicationStatus[]> = {
  submitted: ['submitted', 'in_progress'],
  resubmission: ['resubmission_requested'],
  accepted: ['approved'],
  rejected: ['rejected'],
};

const PAGE_SIZE = 10;

export default function ApplicationsList() {
  const { user } = useAuth();
  const { resolvedLicenseeId } = usePpoc();
  const { activeSectorId, availableSectors } = useActiveSector();
  const portalContext = useEffectivePortalContext();
  const [searchParamsRaw, setSearchParams] = useSearchParams();
  const typeFilter = searchParamsRaw.get('type'); // 'pre' | 'post' | null
  const { hasModuleAccess, enforceDynamic } = useUserDynamicPermissions();
  const navigate = useNavigate();
  const [applications, setApplications] = useState<Application[]>([]);
  const [sectors, setSectors] = useState<Record<string, string>>({});
  const [subSectors, setSubSectors] = useState<Record<string, string>>({});
  const [categories, setCategories] = useState<Record<string, string>>({});
  const [services, setServices] = useState<Record<string, string>>({});
  /** Lazy-loaded per-application action history. Populated on row expand. */
  const [actionsByApp, setActionsByApp] = useState<Record<string, ActionEvent[]>>({});
  const [actionsLoadingId, setActionsLoadingId] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [searchMode, setSearchMode] = useState<SearchMode>('contains');
  const initialStatus = searchParamsRaw.get('status') || 'all';
  const statusParam = searchParamsRaw.get('status') || 'all';
  const versionParam = searchParamsRaw.get('version') || 'all';
  // SLA drill-down from the supervisory dashboard. Values: 'pending' | 'breached' | 'due_soon' | null.
  // When present, the RPC restricts to applications matching that SLA bucket
  // (status in submitted-set, plus optional submitted_at age window) so the
  // list count exactly matches the dashboard metric.
  const [statusFilter, setStatusFilter] = useState<string>(initialStatus);
  const rawSlaFilter = searchParamsRaw.get('sla'); // re-evaluates on URL change
  const slaFilter: ApplicationQueueSlaBucket | null = rawSlaFilter === 'pending' || rawSlaFilter === 'breached' || rawSlaFilter === 'due_soon'
    ? rawSlaFilter
      : null;
  // Workflow-instance SLA bucket — set when drilling from the dashboard
  // SLA widget. Values: 'healthy' | 'warning' | 'breached'.
  const rawWorkflowSla = searchParamsRaw.get('workflowSla');
  const workflowSlaFilter: SlaStatus | null =
    rawWorkflowSla === 'healthy' || rawWorkflowSla === 'warning' || rawWorkflowSla === 'breached'
      ? rawWorkflowSla
      : null;
  const [slaSort, setSlaSort] = useState<'none' | 'asc' | 'desc'>('none');
  const rawStatusGroup = searchParamsRaw.get('statusGroup');
  const statusGroupFilter: ApplicationQueueStatusGroup | null =
    rawStatusGroup === 'pending' || rawStatusGroup === 'returned' || rawStatusGroup === 'approved' || rawStatusGroup === 'rejected'
      ? rawStatusGroup
      : null;
  const [page, setPage] = useState(0);
  const [expandedId, setExpandedId] = useState<string | null>(null);
  const [paymentDialogOpen, setPaymentDialogOpen] = useState(false);
  const [selectedPaymentApp, setSelectedPaymentApp] = useState<{ payment: PaymentInfo; applicantName: string; applicationNumber: string; applicantId: string } | null>(null);
  const [refreshKey, setRefreshKey] = useState(0);
  const [totalCount, setTotalCount] = useState(0);
  const [statCounts, setStatCounts] = useState({ total: 0, approved: 0, pending: 0, rejected: 0 });
  const [exporting, setExporting] = useState(false);
  const [cancellingId, setCancellingId] = useState<string | null>(null);
  const [groupByOrder, setGroupByOrder] = useState<GroupByField[]>(['license_type', 'sector', 'sub_sector']);
  const [groupingEnabled, setGroupingEnabled] = useState(false);
  const [collapsedGroups, setCollapsedGroups] = useState<Set<string>>(new Set());
  const [versions, setVersions] = useState<Record<string, FormVersionRow>>({});
  const [templates, setTemplates] = useState<Record<string, FormTemplateRow>>({});
  /** application_id → { license_number, status } for approved apps */
  const [licensesByApp, setLicensesByApp] = useState<Record<string, { license_number: string; status: string }>>({});
  const [versionFilter, setVersionFilter] = useState<string>(versionParam);
  const [versionSort, setVersionSort] = useState<'none' | 'asc' | 'desc'>('none');
  const [compareMode, setCompareMode] = useState(false);
  const [selectedForCompare, setSelectedForCompare] = useState<string[]>([]);
  const [compareDialogOpen, setCompareDialogOpen] = useState(false);
  const [comparePickerOpen, setComparePickerOpen] = useState(false);
  const [comparePayload, setComparePayload] = useState<{
    formName: string;
    left: { id: string; label: string; versionId: string | null; data: Record<string, any> };
    right: { id: string; label: string; versionId: string | null; data: Record<string, any> };
  } | null>(null);
  const isInternal = !!user && !portalContext.loading && (portalContext.isInternal || (enforceDynamic ? hasModuleAccess('application_management') : INTERNAL_ROLES.includes(user.role)));
  const applicantStates = useApplicationActionStates(applications.map(app => app.id), !portalContext.loading && !isInternal);
  const newApplicationPath = typeFilter === 'post' ? '/post-license/new' : '/pre-license/new';
  const showApplicationTypeChooser = !isInternal && !portalContext.loading && portalContext.isLicensee && !typeFilter;
  const validActiveSectorId = activeSectorId && availableSectors.some((sector) => sector.id === activeSectorId)
    ? activeSectorId
    : null;
  // External users (applicant / licensee) are never sector-scoped on their own list.
  const listSectorId = sectorParamForAudience(isInternal, validActiveSectorId);

  // The list RPC does not return request_kind; read it from applications
  // (RLS-scoped) so Pre/Post uses the server classification, not a guess.
  const withRequestKinds = async (rows: any[]) => {
    const ids = rows.map((r) => r.id).filter(Boolean);
    if (ids.length === 0) return rows;
    const kinds: Record<string, string> = {};
    for (let i = 0; i < ids.length; i += 200) {
      const { data } = await supabase
        .from('applications' as any)
        .select('id, request_kind')
        .in('id', ids.slice(i, i + 200));
      ((data || []) as any[]).forEach((k) => { if (k.request_kind) kinds[k.id] = k.request_kind; });
    }
    return attachRequestKinds(rows, kinds);
  };

  // Bounded reference data — small admin-config tables. Loaded once.
  // Profiles, pre_license_users, payments, and approval_actions are NO LONGER
  // bulk-loaded — the get_application_list_page RPC embeds applicant name/email,
  // payment summary, and action count per row.
  useEffect(() => {
    async function loadRefs() {
      const [sectorRes, subSectorRes, catRes, svcRes, fvRes, ftRes] = await Promise.all([
        supabase.from('sectors').select('id, name'),
        supabase.from('sub_sectors').select('id, name'),
        supabase.from('categories').select('id, name'),
        supabase.from('services').select('id, name'),
        supabase.from('form_versions').select('id, template_id, version, semantic_version, status, effective_from, effective_until, published_at'),
        supabase.from('form_templates').select('id, name'),
      ]);
      if (sectorRes.data) setSectors(Object.fromEntries((sectorRes.data as any[]).map(s => [s.id, s.name])));
      if (subSectorRes.data) setSubSectors(Object.fromEntries((subSectorRes.data as any[]).map(s => [s.id, s.name])));
      if (catRes.data) setCategories(Object.fromEntries((catRes.data as any[]).map(c => [c.id, c.name])));
      if (svcRes.data) setServices(Object.fromEntries((svcRes.data as any[]).map(s => [s.id, s.name])));
      if (fvRes.data) setVersions(Object.fromEntries((fvRes.data as any[]).map(v => [v.id, v as FormVersionRow])));
      if (ftRes.data) setTemplates(Object.fromEntries((ftRes.data as any[]).map(t => [t.id, t as FormTemplateRow])));
    }
    loadRefs();
  }, []);

  // Debounce free-text search to avoid an RPC call on every keystroke.
  const [debouncedSearch, setDebouncedSearch] = useState(search);
  useEffect(() => {
    const t = setTimeout(() => setDebouncedSearch(search), 300);
    return () => clearTimeout(t);
  }, [search]);

  useEffect(() => {
    setStatusFilter(statusParam);
  }, [statusParam]);

  useEffect(() => {
    setVersionFilter(versionParam);
  }, [versionParam]);

  useEffect(() => {
    setPage(0);
  }, [statusParam, slaFilter, statusGroupFilter, debouncedSearch, searchMode, versionParam, typeFilter, validActiveSectorId]);

  // Page of applications — fully server-driven via the get_application_list_page RPC.
  // The RPC handles: visibility (applicant vs internal), draft hiding for internal,
  // status filter (incl. resubmission_requested → query_raised), version filter,
  // text search across application#/applicant name/email, sorting, and total count.
  // It also embeds applicant name/email, taxonomy labels, resolved payment state, and
  // approval_actions count per row — eliminating the previous N+1 fetches.
  useEffect(() => {
    let cancelled = false;
    async function loadPage() {
      setLoading(true);
      // Grouping and pre/post views need the full filtered set. The RPC caps
      // each page at 200 rows, so page through every row before filtering
      // (otherwise older applications silently disappear).
      const groupingMode = groupingEnabled;
      const clientPaginate = !!typeFilter;
      const fetchAll = groupingMode || clientPaginate;

      const rpcParams = {
        _page: page,
        _page_size: PAGE_SIZE,
        _search: debouncedSearch || null,
        _search_mode: searchMode,
        _status: statusFilter === 'all' ? null : statusFilter,
        _version_id: versionFilter === 'all' ? null : versionFilter,
        _sort_by: 'created_at',
        _sort_dir: 'desc',
        _licensee_id: resolvedLicenseeId,
        // Applicants see all of their own applications in every sector.
        _sector_id: listSectorId,
        _sla: slaFilter || null,
        _status_group: statusGroupFilter || null,
      };
      let data: any[] | null = null;
      let error: any = null;
      try {
        data = fetchAll
          ? await fetchAllListPages((p, size) =>
              supabase.rpc('get_application_list_page' as any, { ...rpcParams, _page: p, _page_size: size }) as any)
          : await (async () => {
              const res = await supabase.rpc('get_application_list_page' as any, rpcParams);
              if (res.error) throw res.error;
              return res.data as any[];
            })();
      } catch (e) {
        error = e;
      }

      if (import.meta.env.DEV) {
        console.log('licensee context', {
          userId: user?.id,
          role: user?.role,
          profileLicenseeId: user?.licenseeId ?? null,
          resolvedLicenseeId,
          activeSectorId: validActiveSectorId,
        });
      }

      if (cancelled) return;
      if (error) {
        toast.error(error.message || 'Failed to load applications');
        setApplications([]);
        setTotalCount(0);
        setLoading(false);
        return;
      }

      let rows = await withRequestKinds((data as any[]) || []);
      if (cancelled) return;
      // Classification comes from the server-owned applications.request_kind.
      if (typeFilter === 'post') {
        rows = rows.filter((r: any) => isPostLicenseApplicationRow(r));
      } else if (typeFilter === 'pre') {
        rows = rows.filter((r: any) => !isPostLicenseApplicationRow(r));
      }
      // When pre/post filter is active, paginate the filtered rows client-side
      // so totalCount and the visible slice reflect the filter.
      if (clientPaginate && !groupingMode) {
        setTotalCount(rows.length);
        // Derive stat counts from the filtered set so header tiles match the list.
        const PENDING = new Set(['submitted', 'under_review', 'in_progress', 'clarification_requested', 'resubmission_requested', 'query_raised']);
        setStatCounts({
          total: rows.length,
          approved: rows.filter((r: any) => r.status === 'approved').length,
          rejected: rows.filter((r: any) => r.status === 'rejected').length,
          pending: rows.filter((r: any) => PENDING.has(r.status)).length,
        });
        const start = page * PAGE_SIZE;
        rows = rows.slice(start, start + PAGE_SIZE);
      } else {
        setTotalCount(rows[0]?.total_count ? Number(rows[0].total_count) : 0);
      }

      setApplications(rows.map((r: any): Application => ({
        id: r.id,
        application_number: r.application_number,
        applicant_id: r.applicant_id,
        applicant_name: r.applicant_name,
        applicant_email: r.applicant_email,
        license_type: r.license_type,
        status: r.status,
        data: r.data || {},
        submitted_at: r.submitted_at,
        created_at: r.created_at,
        form_version_id: r.form_version_id,
        sector_id: r.sector_id,
        resolved_sector_id: r.resolved_sector_id,
        sub_sector_id: r.sub_sector_id,
        category_id: r.category_id,
        service_id: r.service_id,
        sector_name: r.sector_name,
        sub_sector_name: r.sub_sector_name,
        category_name: r.category_name,
        service_name: r.service_name,
        payment: r.payment_id ? {
          id: r.payment_id,
          amount: r.payment_amount,
          status: r.payment_status,
          currency: r.payment_currency ?? null,
          payment_method: r.payment_method,
          paid_at: r.payment_paid_at,
        } : null,
        action_count: r.action_count ?? 0,
      })));
      if (import.meta.env.DEV && rows.length === 0) {
        console.log('applications empty state debug', {
          userId: user?.id,
          role: user?.role,
          profileLicenseeId: user?.licenseeId ?? null,
          resolvedLicenseeId,
          activeSectorId: validActiveSectorId,
          rpcParams,
          returnedCount: 0,
        });
      }
      setLoading(false);
    }
    loadPage();
    return () => { cancelled = true; };
  }, [refreshKey, page, statusFilter, slaFilter, statusGroupFilter, versionFilter, debouncedSearch, searchMode, groupingEnabled, resolvedLicenseeId, typeFilter, listSectorId, user?.id, user?.role, user?.licenseeId]);

  // Fetch license number + status for approved applications so we can render
  // them in the Status column (licensee view especially needs this).
  useEffect(() => {
    const approvedIds = applications.filter(a => a.status === 'approved').map(a => a.id);
    if (approvedIds.length === 0) { setLicensesByApp({}); return; }
    let cancelled = false;
    (async () => {
      const { data } = await supabase
        .from('licenses')
        .select('application_id, license_number, status')
        .in('application_id', approvedIds);
      if (cancelled || !data) return;
      const map: Record<string, { license_number: string; status: string }> = {};
      (data as any[]).forEach(l => {
        if (l.application_id) map[l.application_id] = { license_number: l.license_number, status: l.status };
      });
      setLicensesByApp(map);
    })();
    return () => { cancelled = true; };
  }, [applications]);



  // Header stat counts via dedicated RPC. Pending INCLUDES in_progress.
  // Skipped when a pre/post type filter is active — stats are derived from the
  // filtered list inside loadPage() so totals match the visible rows.
  useEffect(() => {
    if (typeFilter) return;
    async function loadStats() {
      const { data, error } = await supabase.rpc('get_application_list_stats' as any, {
        _licensee_id: resolvedLicenseeId,
        _sector_id: listSectorId,
      });
      if (error) return;
      const s = (data as any) || {};
      setStatCounts({
        total: s.total || 0,
        approved: s.approved || 0,
        rejected: s.rejected || 0,
        pending: s.pending || 0,
      });
    }
    loadStats();
  }, [refreshKey, resolvedLicenseeId, listSectorId, typeFilter]);

  // Lazy-load action history for a single application when its row is expanded.
  const ensureActionsLoaded = async (appId: string) => {
    if (actionsByApp[appId]) return;
    setActionsLoadingId(appId);
    const { data, error } = await supabase.rpc('get_application_actions' as any, {
      _application_id: appId,
    });
    setActionsLoadingId(null);
    if (error) {
      toast.error('Failed to load history');
      return;
    }
    const evts = ((data as any[]) || []).map((a: any): ActionEvent => ({
      id: a.id,
      application_id: a.application_id,
      action: a.action,
      comments: a.comments,
      actor_id: a.actor_id,
      actor_email: a.actor_email || a.actor_name || a.actor_id,
      actor_name: a.actor_name,
      created_at: a.created_at,
    }));
    setActionsByApp(prev => ({ ...prev, [appId]: evts }));
  };

  // CSV export — uses the same RPC, paginated, capped at 5000 rows.
  // Honors current server-side filters AND search.
  const exportFilteredCsv = async () => {
    setExporting(true);
    try {
      // Staff need the export permission; applicants export only their own
      // applications, which the list has already returned to them.
      if (exportNeedsStaffPermission({ loading: portalContext.loading, isInternal })) {
        await authorizedExport('application_management', 'export', { source: 'ApplicationsList' });
      }
      const MAX = 5000;
      const PAGE = 200;
      let all: any[] = [];
      let offset = 0;
      while (offset < MAX) {
        const { data, error } = await supabase.rpc('get_application_list_page' as any, {
          _page: Math.floor(offset / PAGE),
          _page_size: PAGE,
          _search: debouncedSearch || null,
          _search_mode: searchMode,
          _status: statusFilter === 'all' ? null : statusFilter,
          _version_id: versionFilter === 'all' ? null : versionFilter,
          _sort_by: 'created_at',
          _sort_dir: 'desc',
          _licensee_id: resolvedLicenseeId,
          _sector_id: listSectorId,
          _sla: slaFilter || null,
          _status_group: statusGroupFilter || null,
        });
        if (error) throw error;
        let rows = await withRequestKinds((data as any[]) || []);
        if (typeFilter === 'post') {
          rows = rows.filter((r: any) => isPostLicenseApplicationRow(r));
        } else if (typeFilter === 'pre') {
          rows = rows.filter((r: any) => !isPostLicenseApplicationRow(r));
        }
        all = all.concat(rows);
        offset += PAGE;
        if (((data as any[]) || []).length < PAGE) break;
      }
      if (all.length === 0) {
        toast.info('No applications match the current filter.');
        return;
      }
      const csv = buildCsv(all as any, {
        applicantNameById: (id: string) => {
          const row = all.find((r: any) => r.applicant_id === id);
          return row?.applicant_name || '—';
        },
        sectorNameById: sectors,
        subSectorNameById: subSectors,
        categoryNameById: categories,
        serviceNameById: services,
        statusLabelById: APPLICATION_STATUS_LABELS as Record<string, string>,
        statusLabelFor: isInternal ? (row) => staffStatusLabel(row as any) : (row) => applicantStatusLabel(row as any, applicantStates.data?.[(row as any).id]?.payment_locked),
      });
      const blob = new Blob(['\uFEFF' + csv], { type: 'text/csv;charset=utf-8;' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `applications-${new Date().toISOString().slice(0, 10)}.csv`;
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      URL.revokeObjectURL(url);
      toast.success(`Exported ${all.length} application${all.length === 1 ? '' : 's'}${all.length >= MAX ? ' (capped at 5000 — narrow filters for full export)' : ''}.`);
      logExport({
        object_type: 'application',
        format: 'CSV',
        record_count: all.length,
        record_ids: (all as any[]).map(r => r.id).filter(Boolean).slice(0, 500),
      }).catch(() => {});
    } catch (err: any) {
      toast.error(err?.code === '42501' ? 'You do not have permission to export this list.' : (err?.message || 'Export failed'));
    } finally {
      setExporting(false);
    }
  };

  const getApplicantName = (id: string) => {
    const a = applications.find(x => x.applicant_id === id);
    return a?.applicant_name || '—';
  };

  const getAppActions = (appId: string): ActionEvent[] => actionsByApp[appId] || [];

  const resolveField = (app: Application, field: string): string => {
    // Prefer the embedded label from the RPC (no extra lookup needed).
    switch (field) {
      case 'sector_id':     return app.sector_name     || '—';
      case 'sub_sector_id': return app.sub_sector_name || '—';
      case 'category_id':   return app.category_name   || '—';
      case 'service_id':    return app.service_name    || '—';
      default:              return '—';
    }
  };

  /** Returns the form-template → version-id map embedded in app.data, with backward-compat for legacy form_version_id. */
  const getAppVersionEntries = (app: Application): { templateId: string; versionId: string | null }[] => {
    const data = (app.data || {}) as any;
    const map: Record<string, string> = data.form_version_ids || {};
    const templateIds: string[] = Array.isArray(data.form_template_ids) ? data.form_template_ids : Object.keys(map);
    if (templateIds.length === 0 && app.form_version_id) {
      const v = versions[app.form_version_id];
      return [{ templateId: v?.template_id || '—', versionId: app.form_version_id }];
    }
    return templateIds.map(tid => ({ templateId: tid, versionId: map[tid] || null }));
  };

  const formatVersionLabel = (versionId: string | null): string => {
    if (!versionId) return 'v?';
    const v = versions[versionId];
    if (!v) return 'v?';
    return v.semantic_version || `v${v.version}`;
  };

  const versionStatusVariant = (status?: string): any => {
    switch (status) {
      case 'published': return 'approved';
      case 'draft': return 'draft';
      case 'archived': return 'secondary';
      case 'scheduled': return 'pending';
      default: return 'outline';
    }
  };

  /** Distinct versions referenced by current applications — for filter dropdown */
  const versionFilterOptions = useMemo(() => {
    const seen = new Map<string, { id: string; label: string; templateName: string }>();
    applications.forEach(app => {
      getAppVersionEntries(app).forEach(({ templateId, versionId }) => {
        if (!versionId || seen.has(versionId)) return;
        const tmpl = templates[templateId]?.name || 'Form';
        seen.set(versionId, { id: versionId, label: formatVersionLabel(versionId), templateName: tmpl });
      });
    });
    return Array.from(seen.values()).sort((a, b) =>
      `${a.templateName} ${a.label}`.localeCompare(`${b.templateName} ${b.label}`)
    );
  }, [applications, versions, templates]);

  const matchSearch = (value: string, query: string, mode: SearchMode): boolean => {
    const v = value.toLowerCase();
    const q = query.toLowerCase();
    switch (mode) {
      case 'starts_with': return v.startsWith(q);
      case 'exact': return v === q;
      case 'contains': default: return v.includes(q);
    }
  };

  const filtered = useMemo(() => {
    // All visibility / status / version / search filters are applied server-side
    // by get_application_list_page. Only client-side version sort remains here.
    const list = applications.slice();
    if (versionSort !== 'none') {
      const versionScore = (app: Application): number => {
        const entries = getAppVersionEntries(app);
        const nums = entries.map(e => versions[e.versionId || '']?.version ?? -1);
        return nums.length ? Math.max(...nums) : -1;
      };
      list.sort((a, b) => {
        const diff = versionScore(a) - versionScore(b);
        return versionSort === 'asc' ? diff : -diff;
      });
    }
    return list;
  }, [applications, versions, versionSort]);

  // Centralized workflow-instance SLA map for the currently visible apps.
  // Same hook powers the dashboard widget — guarantees identical status logic.
  const visibleAppIds = useMemo(() => filtered.map(a => a.id), [filtered]);
  const { byEntityId: slaByApp } = useWorkflowSlaInstances({
    entityType: 'application',
    entityIds: visibleAppIds,
  });
  const { byEntityId: totalSlaByApp } = useWorkflowTotalSla({
    entityType: 'application',
    entityIds: visibleAppIds,
  });

  const getSlaForApp = (appId: string) => {
    const entry = slaByApp.get(appId);
    if (!entry) return null;
    return computeWorkflowSLA(entry.slaInput);
  };

  // Always sort by created_at DESC so newest applications show first.
  const sortedFiltered = useMemo(() => {
    let list = [...filtered].sort(
      (a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime()
    );
    if (workflowSlaFilter) {
      list = list.filter(a => slaByApp.get(a.id)?.status === workflowSlaFilter);
    }
    if (slaSort !== 'none') {
      const score = (a: any) => {
        const e = slaByApp.get(a.id);
        if (!e) return slaSort === 'asc' ? Number.POSITIVE_INFINITY : Number.NEGATIVE_INFINITY;
        // Higher consumption / breach = "worse". Sort asc => healthiest first.
        return e.percentConsumed;
      };
      list.sort((a, b) => slaSort === 'asc' ? score(a) - score(b) : score(b) - score(a));
    }
    return list;
  }, [filtered, slaByApp, slaSort, workflowSlaFilter]);

  // Server-driven pagination: totalCount comes from the .range() count.
  const totalPages = groupingEnabled ? 0 : Math.max(1, Math.ceil(totalCount / PAGE_SIZE));
  const paged = sortedFiltered;

  const approved = statCounts.approved;
  const pending = statCounts.pending;
  const rejected = statCounts.rejected;

  const resolveGroupValue = (app: Application, field: GroupByField): string => {
    const data = app.data as any;
    switch (field) {
      case 'license_type':
        return data?.service_id ? 'Post Licensee' : data?.category_id ? 'Pre Licensee' : 'Unclassified';
      case 'sector':
        return data?.sector_id ? (sectors[data.sector_id] || 'Unknown Sector') : 'No Sector';
      case 'sub_sector':
        return data?.sub_sector_id ? (subSectors[data.sub_sector_id] || 'Unknown Sub-Sector') : 'No Sub-Sector';
      default:
        return 'Other';
    }
  };

  const groupedData = useMemo(() => {
    if (!groupingEnabled) return null;
    type GroupNode = { label: string; children: GroupNode[] | Application[] };
    
    const sortAppsDesc = (apps: Application[]) =>
      [...apps].sort(
        (a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime()
      );

    const buildGroups = (items: Application[], levels: GroupByField[], depth: number): GroupNode[] => {
      if (depth >= levels.length) return [];
      const field = levels[depth];
      const map = new Map<string, Application[]>();
      items.forEach(app => {
        const key = resolveGroupValue(app, field);
        if (!map.has(key)) map.set(key, []);
        map.get(key)!.push(app);
      });
      return Array.from(map.entries())
        .sort((a, b) => a[0].localeCompare(b[0]))
        .map(([label, apps]) => ({
          label,
          children: depth + 1 < levels.length ? buildGroups(apps, levels, depth + 1) : sortAppsDesc(apps),
        }));
    };
    return buildGroups(sortedFiltered, groupByOrder, 0);
  }, [sortedFiltered, groupingEnabled, groupByOrder, sectors, subSectors]);

  const toggleGroup = (key: string) => {
    setCollapsedGroups(prev => {
      const next = new Set(prev);
      if (next.has(key)) next.delete(key); else next.add(key);
      return next;
    });
  };

  const moveGroupField = (field: GroupByField, direction: 'up' | 'down') => {
    setGroupByOrder(prev => {
      const idx = prev.indexOf(field);
      if (idx < 0) return prev;
      const newIdx = direction === 'up' ? idx - 1 : idx + 1;
      if (newIdx < 0 || newIdx >= prev.length) return prev;
      const copy = [...prev];
      [copy[idx], copy[newIdx]] = [copy[newIdx], copy[idx]];
      return copy;
    });
    setCollapsedGroups(new Set());
  };

  const renderAppRow = (app: Application) => {
    const actions = getAppActions(app.id);
    const isExpanded = expandedId === app.id;
    const sectorName = resolveField(app, 'sector_id');
    const subSectorName = resolveField(app, 'sub_sector_id');
    const categoryName = resolveField(app, 'category_id');
    const serviceName = resolveField(app, 'service_id');
    const catSvc = [categoryName, serviceName].filter(v => v !== '—').join(' / ') || '—';
    const payment = app.payment || null;
    const versionEntries = getAppVersionEntries(app);
    const isSelectedForCompare = selectedForCompare.includes(app.id);
    const isPostLicenseApplication = isPostLicenseApplicationRow(app as any);
    const actionState = applicantStates.data?.[app.id];
    const applicantActions = applicantApplicationActions(app, user?.id, actionState);
    const editHref = isPostLicenseApplication
      ? `/post-licensee/applications/${app.id}/forms`
      : `/applications/${app.id}/continue?draft=${app.id}&mode=continue`;
    return (
      <Fragment key={app.id}>
        <TableRow
          className="cursor-pointer hover:bg-muted/50"
          onClick={() => {
            if (compareMode) {
              setSelectedForCompare(prev => {
                if (prev.includes(app.id)) return prev.filter(id => id !== app.id);
                if (prev.length >= 2) {
                  toast.info('Only two submissions can be compared. Deselect one first.');
                  return prev;
                }
                return [...prev, app.id];
              });
              return;
            }
            navigate(`/applications/${app.id}`);
          }}
        >
          {compareMode && (
            <TableCell onClick={e => e.stopPropagation()}>
              <Checkbox
                checked={isSelectedForCompare}
                onCheckedChange={(v) => {
                  setSelectedForCompare(prev => {
                    if (v) {
                      if (prev.includes(app.id)) return prev;
                      if (prev.length >= 2) {
                        toast.info('Only two submissions can be compared.');
                        return prev;
                      }
                      return [...prev, app.id];
                    }
                    return prev.filter(id => id !== app.id);
                  });
                }}
                aria-label={`Select ${app.application_number} for comparison`}
              />
            </TableCell>
          )}
          <TableCell className="font-mono font-medium text-sm">{app.application_number}</TableCell>
          <TableCell>{getApplicantName(app.applicant_id)}</TableCell>
          <TableCell className="text-sm">
            {(app.data as any)?.service_id ? 'Post Licensee' : (app.data as any)?.category_id ? 'Pre Licensee' : '—'}
          </TableCell>
          <TableCell className="text-sm">{sectorName}</TableCell>
          <TableCell className="text-sm">{subSectorName}</TableCell>
          {isInternal && (
            <TableCell className="text-sm">
              {versionEntries.length === 0 ? (
                <span className="text-xs text-muted-foreground">—</span>
              ) : (
                <Popover>
                  <PopoverTrigger asChild onClick={e => e.stopPropagation()}>
                    <Button data-rbac="application_management.view"
                      variant="outline"
                      size="sm"
                      className="h-7 px-2 gap-1.5 text-[11px] font-normal"
                      title="View form/version details"
                    >
                      <FileText className="h-3 w-3" />
                      <span>{versionEntries.length} {versionEntries.length === 1 ? 'Form' : 'Forms'}</span>
                      <span className="text-muted-foreground">·</span>
                      <GitBranch className="h-3 w-3" />
                      <span>{versionEntries.filter(e => e.versionId).length} {versionEntries.filter(e => e.versionId).length === 1 ? 'Ver' : 'Vers'}</span>
                    </Button>
                  </PopoverTrigger>
                  <PopoverContent
                    className="w-[360px] p-0"
                    align="start"
                    onClick={e => e.stopPropagation()}
                  >
                    <div className="px-3 py-2 border-b bg-muted/30">
                      <p className="text-xs font-semibold">Submitted Forms & Versions</p>
                      <p className="text-[10px] text-muted-foreground">{app.application_number}</p>
                    </div>
                    <div className="max-h-72 overflow-y-auto divide-y">
                      {versionEntries.map(({ templateId, versionId }) => {
                        const tmplName = templates[templateId]?.name || 'Form';
                        return (
                          <div key={templateId} className="px-3 py-2 space-y-1">
                            <p className="text-xs font-medium truncate" title={tmplName}>{tmplName}</p>
                            <div className="flex flex-wrap items-center gap-1.5">
                              <Badge variant="outline" className="text-[10px]">
                                <GitBranch className="h-3 w-3 mr-1" />{formatVersionLabel(versionId)}
                              </Badge>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                    {isInternal && versionEntries.length > 0 && (
                      <div className="px-3 py-2 border-t bg-muted/20">
                        <Button
                          variant="ghost"
                          size="sm"
                          className="h-7 w-full justify-start text-xs"
                          onClick={() => {
                            if (!compareMode) setCompareMode(true);
                            setSelectedForCompare(prev => {
                              if (prev.includes(app.id)) return prev;
                              if (prev.length >= 2) {
                                toast.info('Two submissions already selected. Open Compare to proceed.');
                                return prev;
                              }
                              const next = [...prev, app.id];
                              if (next.length === 2) setComparePickerOpen(true);
                              return next;
                            });
                          }}
                        >
                          <GitCompareArrows className="h-3.5 w-3.5 mr-2" />
                          {selectedForCompare.includes(app.id)
                            ? 'Selected for compare'
                            : selectedForCompare.length === 1
                              ? 'Compare with selected submission'
                              : 'Select for comparison'}
                        </Button>
                      </div>
                    )}
                  </PopoverContent>
                </Popover>
              )}
            </TableCell>
          )}
          <TableCell className="text-sm max-w-[180px] truncate">{catSvc}</TableCell>
          <TableCell>
            {payment ? (
              <div
                className="flex items-center gap-1.5 cursor-pointer hover:opacity-80"
                onClick={e => {
                  e.stopPropagation();
                  setSelectedPaymentApp({
                    payment,
                    applicantName: getApplicantName(app.applicant_id),
                    applicationNumber: app.application_number,
                    applicantId: app.applicant_id,
                  });
                  setPaymentDialogOpen(true);
                }}
              >
                <span className="text-xs font-medium">{formatRecordMoney(payment.amount, payment.currency)}</span>
                  <Badge variant={paymentBadgeVariant(payment.status) as any} className="text-[10px]">
                    {paymentStatusLabel(payment.status)}
                </Badge>
              </div>
            ) : (
              <span className="text-xs text-muted-foreground">—</span>
            )}
          </TableCell>
          <TableCell>
            <Badge variant={statusBadgeVariant(app.status) as any} className="text-xs w-fit">
              {isInternal ? staffStatusLabel(app) : applicantStatusLabel(app, actionState?.payment_locked)}
            </Badge>
            {!isInternal && app.status === 'rejected' && (
              <button
                type="button"
                className="mt-1 block text-[10px] font-medium text-amber-700 underline underline-offset-2"
                onClick={e => { e.stopPropagation(); navigate(`/applications/${app.id}#appeal`); }}
              >
                Appeal available
              </button>
            )}
          </TableCell>

          <TableCell>
            {app.status === 'approved' && licensesByApp[app.id] ? (
              <div className="flex flex-col gap-1">
                <span className="inline-flex items-center gap-1 font-mono text-[11px] text-foreground">
                  <Shield className="h-3 w-3 text-primary" />
                  {licensesByApp[app.id].license_number}
                </span>
                <LicenseStatusBadge status={licensesByApp[app.id].status} />
              </div>
            ) : (
              <Badge variant="outline" className="text-[10px] font-normal text-muted-foreground whitespace-nowrap">
                {licencePlaceholderLabel(app.status)}
              </Badge>
            )}
          </TableCell>
          <TableCell>
            {(() => {
              const sla = getSlaForApp(app.id);
              if (!sla || sla.status === 'unknown') {
                return (
                  <div className="flex flex-col gap-1 min-w-[110px]">
                    <span className="text-xs text-muted-foreground">No SLA</span>
                  </div>
                );
              }
              return (
                <div className="flex flex-col gap-0.5 min-w-[110px]">
                  <SlaStatusBadge sla={sla} />
                  {typeof sla.remainingHours === 'number' && (
                    <span className={`text-[10px] font-medium ${sla.status === 'breached' ? 'text-red-600' : sla.status === 'warning' ? 'text-amber-700' : 'text-emerald-700'}`}>
                      {sla.status === 'breached'
                        ? `Overdue ${Math.abs(Math.round(sla.remainingHours))}h`
                        : `${Math.max(0, Math.round(sla.remainingHours))}h left`}
                    </span>
                  )}
                </div>
              );
            })()}
          </TableCell>
          <TableCell>
            <TotalSlaBadge entry={totalSlaByApp.get(app.id)} />
          </TableCell>
          <TableCell className="text-sm text-muted-foreground whitespace-nowrap">
            {formatDateTime(app.submitted_at || app.created_at)}
          </TableCell>
          <TableCell>
            {(app.action_count ?? 0) > 0 ? (
              <Button
                variant="ghost"
                size="sm"
                className="gap-1"
                onClick={e => {
                  e.stopPropagation();
                  if (isExpanded) {
                    setExpandedId(null);
                  } else {
                    setExpandedId(app.id);
                    void ensureActionsLoaded(app.id);
                  }
                }}
              >
                <MessageSquare className="h-4 w-4" />
                <span className="text-xs">{app.action_count}</span>
                {isExpanded ? <ChevronUp className="h-3 w-3" /> : <ChevronDown className="h-3 w-3" />}
              </Button>
            ) : (
              <span className="text-xs text-muted-foreground">—</span>
            )}
          </TableCell>
          <TableCell className="text-right" onClick={e => e.stopPropagation()}>
            <RowActionsMenu disabled={cancellingId === app.id} actions={[
              { label: 'View', icon: Eye, onClick: () => navigate(`/applications/${app.id}${isInternal ? '' : '?view=readonly'}`) },
              {
                label: 'Edit', icon: Pencil,
                onClick: () => navigate(editHref),
                hidden: !applicantActions.edit,
              },
              {
                label: actionState?.can_complete ? applicantCompletionLabel(actionState) : 'Payment / receipts', icon: ArrowRight,
                onClick: () => navigate(`/applications/${app.id}?mode=complete&tab=fees`),
                hidden: isInternal || app.applicant_id !== user?.id || !actionState || applicationHasBeenSubmitted(app) || ['cancelled', 'withdrawn', 'rejected'].includes(app.status) || applicantActions.edit,
              },
              {
                label: 'Lodge an appeal', icon: Gavel, separator: true,
                hidden: !(!isInternal && app.status === 'rejected'),
                onClick: () => navigate(`/applications/${app.id}#appeal`),
              },
              {
                label: 'Withdraw Application', icon: Ban,
                hidden: isInternal || app.applicant_id !== user?.id || !isWithdrawalEligibleStatus(app.status),
                onClick: () => navigate(`/applications/${app.id}?mode=complete&tab=details`),
              },
              {
                label: 'Cancel Application', icon: Ban, destructive: true, separator: true,
                hidden: !applicantActions.cancel,
                onClick: async () => {
                  const confirmation = await Swal.fire({
                    title: 'Cancel application?',
                    text: `${app.application_number} will be cancelled. This action cannot be undone.`,
                    icon: 'warning', showCancelButton: true,
                    confirmButtonText: 'Yes, cancel application', cancelButtonText: 'Keep application',
                    focusCancel: true, reverseButtons: true,
                  });
                  if (!confirmation.isConfirmed) return;
                  setCancellingId(app.id);
                  try {
                    await requireApplicationAction(app.id, 'can_cancel');
                    const { data, error } = await supabase.rpc('cancel_application' as any, {
                      _application_id: app.id,
                      _reason: 'Application cancelled by applicant',
                    });
                    if (error) throw error;
                    const result = data as { success?: boolean; error?: string } | null;
                    if (result?.error) throw new Error(result.error);
                    if (result?.success !== true) throw new Error('Cancellation could not be confirmed. Please refresh and try again.');
                    toast.success('Application cancelled');
                    setApplications(prev => prev.map(a => a.id === app.id ? { ...a, status: 'cancelled' as ApplicationStatus } : a));
                    setActionsByApp(prev => { const next = { ...prev }; delete next[app.id]; return next; });
                    setRefreshKey(key => key + 1);
                  } catch (error) {
                    toast.error(error instanceof Error ? error.message : (error as { message?: string })?.message || 'Unable to cancel application. Please try again.');
                  } finally {
                    setCancellingId(null);
                  }
                },
              },
            ]} />
          </TableCell>
        </TableRow>
        {isExpanded && (
          <TableRow key={`${app.id}-history`}>
            <TableCell colSpan={(isInternal ? 13 : 12) + (compareMode ? 1 : 0)} className="bg-muted/30 p-4">
              <div className="space-y-2 max-h-60 overflow-y-auto">
                <p className="text-xs font-semibold text-muted-foreground mb-2">Application History</p>
                {actionsLoadingId === app.id && actions.length === 0 ? (
                  <div className="flex items-center gap-2 text-xs text-muted-foreground">
                    <Loader2 className="h-3 w-3 animate-spin" /> Loading history…
                  </div>
                ) : actions.length === 0 ? (
                  <p className="text-xs text-muted-foreground">No activity yet.</p>
                ) : actions.map(evt => (
                  <div key={evt.id} className="flex gap-3 items-start border-l-2 border-primary/30 pl-3 py-1">
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2 flex-wrap">
                        <Badge variant="outline" className="text-[10px] capitalize">
                          {evt.action.replace(/_/g, ' ')}
                        </Badge>
                        <span className="text-[10px] text-muted-foreground">
                          {formatDateTime(evt.created_at)}
                        </span>
                      </div>
                      <p className="text-xs text-muted-foreground mt-0.5">by {evt.actor_name || evt.actor_email}</p>
                      {evt.comments && (
                        <p className="text-xs mt-1 italic text-muted-foreground border-l-2 border-muted pl-2">
                          "{evt.comments}"
                        </p>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            </TableCell>
          </TableRow>
        )}
      </Fragment>
    );
  };

  type GroupNode = { label: string; children: GroupNode[] | Application[] };

  const isAppArray = (children: GroupNode[] | Application[]): children is Application[] => {
    return children.length === 0 || 'application_number' in children[0];
  };

  const countApps = (node: GroupNode): number => {
    if (isAppArray(node.children)) return node.children.length;
    return (node.children as GroupNode[]).reduce((sum, c) => sum + countApps(c), 0);
  };

  const renderGrouped = (nodes: GroupNode[], depth: number, parentKey: string): React.ReactNode => {
    const isLeafLevel = depth === groupByOrder.length - 1;
    return (
      <div className={depth === 0 ? 'rounded-lg border bg-card divide-y' : 'divide-y border-l border-border/60 ml-4'}>
        {nodes.map(node => {
          const groupKey = `${parentKey}/${node.label}`;
          const isCollapsed = collapsedGroups.has(groupKey);
          const count = countApps(node);
          const fieldLabel = GROUP_BY_OPTIONS.find(o => o.value === groupByOrder[depth])?.label || '';

          return (
            <div key={groupKey}>
              <button
                className="w-full flex items-center gap-2 px-3 py-1.5 text-left hover:bg-muted/40 transition-colors"
                onClick={() => toggleGroup(groupKey)}
                title={`${fieldLabel}: ${node.label}`}
              >
                {isCollapsed
                  ? <ChevronRight className="h-3.5 w-3.5 text-muted-foreground shrink-0" />
                  : <ChevronDown className="h-3.5 w-3.5 text-muted-foreground shrink-0" />}
                <span className={`truncate ${depth === 0 ? 'text-sm font-semibold' : 'text-xs font-medium'} text-foreground`}>
                  {node.label}
                </span>
                <span className="text-[11px] text-muted-foreground">({count})</span>
              </button>
              {!isCollapsed && (
                isAppArray(node.children) ? (
                  <div className="bg-muted/10 px-2 py-1">
                    <Table>
                      <TableHeader>
                        <TableRow>
                          {compareMode && <TableHead className="w-10"></TableHead>}
                          <TableHead>Application #</TableHead>
                          <TableHead>Applicant</TableHead>
                          <TableHead>License Type</TableHead>
                          <TableHead>Sector</TableHead>
                          <TableHead>Sub Sector</TableHead>
                          {isInternal && <TableHead>Form Version</TableHead>}
                          <TableHead>Category / Service</TableHead>
                          <TableHead>Payment</TableHead>
                          <TableHead>Application Status</TableHead>
                          <TableHead>Licensee Status</TableHead>
                          <TableHead>SLA</TableHead>
                          <TableHead>Total SLA</TableHead>
                          <TableHead>Date</TableHead>
                          <TableHead>History</TableHead>
                          <TableHead className="text-right">Actions</TableHead>
                        </TableRow>
                      </TableHeader>
                      <TableBody>
                        {node.children.map(app => renderAppRow(app))}
                      </TableBody>
                    </Table>
                  </div>
                ) : (
                  <div className="pb-1">
                    {renderGrouped(node.children as GroupNode[], depth + 1, groupKey)}
                  </div>
                )
              )}
            </div>
          );
        })}
      </div>
    );
  };

  const renderTable = () => (
    <>
      <Card>
        <CardContent className="p-0">
          {loading ? (
            <div className="flex items-center justify-center py-12">
              <Loader2 className="h-6 w-6 animate-spin text-muted-foreground" />
            </div>
          ) : (
            <Table>
              <TableHeader>
                <TableRow>
                  {compareMode && <TableHead className="w-10"></TableHead>}
                  <TableHead>Application #</TableHead>
                  <TableHead>Applicant</TableHead>
                  <TableHead>License Type</TableHead>
                  <TableHead>Sector</TableHead>
                  <TableHead>Sub Sector</TableHead>
                  {isInternal && (
                    <TableHead
                      className={versionSort !== 'none' ? 'cursor-pointer select-none' : 'cursor-pointer select-none'}
                      onClick={() => setVersionSort(s => s === 'none' ? 'asc' : s === 'asc' ? 'desc' : 'none')}
                      title="Click to sort by version"
                    >
                      Form Version {versionSort === 'asc' ? '▲' : versionSort === 'desc' ? '▼' : ''}
                    </TableHead>
                  )}
                  <TableHead>Category / Service</TableHead>
                  <TableHead>Payment</TableHead>
                  <TableHead>Application Status</TableHead>
                  <TableHead>Licensee Status</TableHead>
                  <TableHead
                    className="cursor-pointer select-none"
                    onClick={() => setSlaSort(s => s === 'none' ? 'asc' : s === 'asc' ? 'desc' : 'none')}
                    title="Sort by SLA consumption"
                  >
                    SLA {slaSort === 'asc' ? '▲' : slaSort === 'desc' ? '▼' : ''}
                  </TableHead>
                  <TableHead>Total SLA</TableHead>
                  <TableHead>Date</TableHead>
                  <TableHead>History</TableHead>
                  <TableHead className="text-right">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {paged.length === 0 ? (
                  <TableRow>
                    <TableCell colSpan={(isInternal ? 14 : 13) + (compareMode ? 1 : 0)} className="text-center text-muted-foreground py-12">
                      No applications found.
                    </TableCell>
                  </TableRow>
                ) : paged.map(app => renderAppRow(app))}
              </TableBody>
            </Table>
          )}
        </CardContent>
      </Card>

      {totalPages > 1 && (
        <div className="flex items-center justify-between">
          <p className="text-sm text-muted-foreground">
            Showing {totalCount === 0 ? 0 : page * PAGE_SIZE + 1}–{Math.min((page + 1) * PAGE_SIZE, totalCount)} of {totalCount}
          </p>
          <div className="flex items-center gap-2">
            <Button variant="outline" size="sm" disabled={page === 0} onClick={() => setPage(p => p - 1)}>
              <ChevronLeft className="h-4 w-4" />
            </Button>
            <span className="text-sm font-medium">{page + 1} / {totalPages}</span>
            <Button variant="outline" size="sm" disabled={page >= totalPages - 1} onClick={() => setPage(p => p + 1)}>
              <ChevronRight className="h-4 w-4" />
            </Button>
          </div>
        </div>
      )}
    </>
  );

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader
          title={isInternal ? 'License Requests' : 'My Applications'}
          description={isInternal ? 'All pre-license and post-license requests' : 'View and manage your license applications'}
          actions={
            !isInternal && (
              showApplicationTypeChooser ? (
                <DropdownMenu>
                  <DropdownMenuTrigger asChild>
                    <Button data-rbac="application_management.create">
                      <PlusCircle className="h-4 w-4 mr-2" />New Application
                      <ChevronDown className="h-4 w-4 ml-2" />
                    </Button>
                  </DropdownMenuTrigger>
                  <DropdownMenuContent align="end">
                    <DropdownMenuItem data-rbac="application_management.create" onClick={() => navigate('/pre-license/new')}>
                      New Pre-Licensee Application
                    </DropdownMenuItem>
                    {canUsePostLicenceServices({ role: user?.baseRole ?? user?.role, userType: user?.userType, licenseeId: user?.licenseeId }) && (
                      <DropdownMenuItem data-rbac="application_management.create" onClick={() => navigate('/post-license/new')}>
                        New Post-Licensee Application
                      </DropdownMenuItem>
                    )}
                  </DropdownMenuContent>
                </DropdownMenu>
              ) : (
                <Button data-rbac="application_management.create" onClick={() => navigate(newApplicationPath)}>
                  <PlusCircle className="h-4 w-4 mr-2" />New Application
                </Button>
              )
            )
          }
        />

        {(slaFilter || statusGroupFilter || workflowSlaFilter) && (
          <div className="flex items-center gap-2 flex-wrap">
            <Badge variant="secondary" className="text-xs">
              {slaFilter === 'breached' && 'SLA: Breached'}
              {slaFilter === 'due_soon' && 'SLA: Nearing breach'}
              {slaFilter === 'pending' && 'SLA: Pending'}
              {workflowSlaFilter === 'healthy' && 'Workflow SLA: Within SLA'}
              {workflowSlaFilter === 'warning' && 'Workflow SLA: Approaching Breach'}
              {workflowSlaFilter === 'breached' && 'Workflow SLA: Breached'}
              {statusGroupFilter === 'returned' && 'Status: Returned'}
              {statusGroupFilter === 'approved' && 'Status: Approved'}
              {statusGroupFilter === 'rejected' && 'Status: Rejected'}
              {statusGroupFilter === 'pending' && 'Status: Pending'}
            </Badge>
            <Button
              variant="ghost"
              size="sm"
              className="h-7 text-xs"
              onClick={() => { setSearchParams({}); setPage(0); }}
            >
              Clear filter
            </Button>
          </div>
        )}


        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          <StatCard title="Total Requests" value={statCounts.total} icon={<FileText className="h-6 w-6" />} />
          <StatCard title="Approved" value={approved} icon={<CheckCircle className="h-6 w-6" />} variant="success" />
          <StatCard title="Pending" value={pending} icon={<Clock className="h-6 w-6" />} variant="warning" />
          <StatCard title="Rejected" value={rejected} icon={<AlertTriangle className="h-6 w-6" />} variant="danger" />
        </div>

        {/* Search & Filter Bar */}
        <Card>
          <CardContent className="pt-6">
            <div className="flex flex-wrap items-center gap-3">
              <div className="relative flex-1 min-w-[220px] max-w-md">
                <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
                <Input
                  placeholder="Search by App #, Company, Sector, Sub Sector, Version..."
                  className="pl-10"
                  value={search}
                  onChange={e => { setSearch(e.target.value); setPage(0); }}
                />
              </div>
              <Select value={searchMode} onValueChange={v => { setSearchMode(v as SearchMode); setPage(0); }}>
                <SelectTrigger className="w-[150px]"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="contains">Contains</SelectItem>
                  <SelectItem value="starts_with">Starts With</SelectItem>
                  <SelectItem value="exact">Exact Match</SelectItem>
                </SelectContent>
              </Select>
              <Select value={statusFilter} onValueChange={v => { setStatusFilter(v); setPage(0); }}>
                <SelectTrigger className="w-[180px]"><SelectValue placeholder="Filter by status" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="all">All Statuses</SelectItem>
                  {!isInternal && <SelectItem value="draft">Draft</SelectItem>}
                  <SelectItem value="submitted">Submitted</SelectItem>
                  {!isInternal && <SelectItem value="in_progress">In Progress</SelectItem>}
                  <SelectItem value="resubmission_requested">Resubmission Requested</SelectItem>
                  <SelectItem value="approved">Accepted</SelectItem>
                  <SelectItem value="rejected">Rejected</SelectItem>
                  <SelectItem value="cancelled">Cancelled</SelectItem>
                </SelectContent>
              </Select>
              {isInternal && (
                <Select value={versionFilter} onValueChange={v => { setVersionFilter(v); setPage(0); }}>
                  <SelectTrigger className="w-[200px]"><SelectValue placeholder="Filter by form version" /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="all">All Form Versions</SelectItem>
                    {versionFilterOptions.map(opt => (
                      <SelectItem key={opt.id} value={opt.id}>{opt.templateName} — {opt.label}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              )}
              <Button
                variant={groupingEnabled ? 'default' : 'outline'}
                size="sm"
                onClick={() => { setGroupingEnabled(g => !g); setPage(0); setCollapsedGroups(new Set()); }}
              >
                <Layers className="h-4 w-4 mr-2" />
                {groupingEnabled ? 'Grouped' : 'Group By'}
              </Button>
              {isInternal && (
                <Button
                  variant={compareMode ? 'default' : 'outline'}
                  size="sm"
                  onClick={() => {
                    setCompareMode(m => !m);
                    setSelectedForCompare([]);
                  }}
                >
                  <GitCompareArrows className="h-4 w-4 mr-2" />
                  {compareMode ? 'Comparing' : 'Compare'}
                </Button>
              )}
              <Button data-rbac="application_management.export" variant="outline" size="sm" className="ml-auto" disabled={exporting} onClick={exportFilteredCsv}>
                {exporting ? <Loader2 className="h-4 w-4 mr-2 animate-spin" /> : <Download className="h-4 w-4 mr-2" />}
                Export CSV
              </Button>
            </div>

            {compareMode && (
              <div className="mt-3 flex flex-wrap items-center gap-2 rounded-md border border-primary/30 bg-primary/5 px-3 py-2">
                <GitCompareArrows className="h-4 w-4 text-primary" />
                <span className="text-xs font-medium">
                  Select two submissions to compare ({selectedForCompare.length}/2 selected)
                </span>
                {selectedForCompare.map(id => {
                  const a = applications.find(x => x.id === id);
                  return (
                    <Badge key={id} variant="secondary" className="text-[10px] gap-1">
                      {a?.application_number || id}
                      <button
                        onClick={() => setSelectedForCompare(prev => prev.filter(x => x !== id))}
                        className="hover:text-destructive"
                        aria-label="Remove from comparison"
                      >
                        <X className="h-3 w-3" />
                      </button>
                    </Badge>
                  );
                })}
                <div className="flex-1" />
                <Button data-rbac="application_management.view"
                  size="sm"
                  variant="default"
                  disabled={selectedForCompare.length !== 2}
                  onClick={() => setComparePickerOpen(true)}
                >
                  Compare submissions
                </Button>
                <Button size="sm" variant="ghost" onClick={() => { setCompareMode(false); setSelectedForCompare([]); }}>
                  Cancel
                </Button>
              </div>
            )}

            {/* Grouping configuration */}
            {groupingEnabled && (
              <div className="mt-4 pt-4 border-t border-border">
                <p className="text-xs font-medium text-muted-foreground mb-2">Grouping Priority (drag order):</p>
                <div className="flex flex-wrap items-center gap-2">
                  {groupByOrder.map((field, idx) => {
                    const opt = GROUP_BY_OPTIONS.find(o => o.value === field);
                    return (
                      <div key={field} className="flex items-center gap-1 rounded-md border border-border bg-muted/50 px-3 py-1.5">
                        <span className="text-xs font-medium">{idx + 1}. {opt?.label}</span>
                        <Button
                          variant="ghost" size="sm" className="h-5 w-5 p-0"
                          disabled={idx === 0}
                          onClick={() => moveGroupField(field, 'up')}
                        >
                          <ChevronUp className="h-3 w-3" />
                        </Button>
                        <Button
                          variant="ghost" size="sm" className="h-5 w-5 p-0"
                          disabled={idx === groupByOrder.length - 1}
                          onClick={() => moveGroupField(field, 'down')}
                        >
                          <ChevronDown className="h-3 w-3" />
                        </Button>
                      </div>
                    );
                  })}
                </div>
              </div>
            )}
          </CardContent>
        </Card>

        {/* Application List */}
        <div className="space-y-4">
          {groupingEnabled && groupedData ? renderGrouped(groupedData, 0, '') : renderTable()}
        </div>

        <PaymentVerificationDialog
          open={paymentDialogOpen}
          onOpenChange={setPaymentDialogOpen}
          payment={selectedPaymentApp?.payment || null}
          applicantName={selectedPaymentApp?.applicantName || ''}
          applicationNumber={selectedPaymentApp?.applicationNumber || ''}
          applicantId={selectedPaymentApp?.applicantId || ''}
          isAdminView={isInternal}
          onVerified={() => {
            setRefreshKey(k => k + 1);
          }}
        />

        <CompareSubmissionPicker
          open={comparePickerOpen}
          onOpenChange={setComparePickerOpen}
          appA={applications.find(a => a.id === selectedForCompare[0]) || null}
          appB={applications.find(a => a.id === selectedForCompare[1]) || null}
          templates={templates}
          getApplicantName={getApplicantName}
          getAppVersionEntries={getAppVersionEntries}
          onConfirm={(payload) => {
            setComparePayload(payload);
            setComparePickerOpen(false);
            setCompareDialogOpen(true);
          }}
        />

        {comparePayload && (
          <SubmissionCompareDialog
            open={compareDialogOpen}
            onOpenChange={setCompareDialogOpen}
            formName={comparePayload.formName}
            left={comparePayload.left}
            right={comparePayload.right}
          />
        )}
      </div>
    </DashboardLayout>
  );
}

interface PickerProps {
  open: boolean;
  onOpenChange: (v: boolean) => void;
  appA: Application | null;
  appB: Application | null;
  templates: Record<string, FormTemplateRow>;
  getApplicantName: (id: string) => string;
  getAppVersionEntries: (app: Application) => { templateId: string; versionId: string | null }[];
  onConfirm: (payload: {
    formName: string;
    left: { id: string; label: string; versionId: string | null; data: Record<string, any> };
    right: { id: string; label: string; versionId: string | null; data: Record<string, any> };
  }) => void;
}

function CompareSubmissionPicker({
  open, onOpenChange, appA, appB, templates,
  getApplicantName, getAppVersionEntries, onConfirm,
}: PickerProps) {
  const entriesA = appA ? getAppVersionEntries(appA) : [];
  const entriesB = appB ? getAppVersionEntries(appB) : [];

  // Templates present in BOTH submissions are easy 1-click compare; the rest can still be picked individually.
  const templateIdsA = new Set(entriesA.map(e => e.templateId));
  const templateIdsB = new Set(entriesB.map(e => e.templateId));
  const sharedTemplateIds = Array.from(templateIdsA).filter(t => templateIdsB.has(t));
  const allTemplateIds = Array.from(new Set([...templateIdsA, ...templateIdsB]));

  const [templateA, setTemplateA] = useState<string>('');
  const [templateB, setTemplateB] = useState<string>('');

  // Auto-pick when shared templates exist
  useEffect(() => {
    if (!open) return;
    if (sharedTemplateIds.length > 0) {
      setTemplateA(sharedTemplateIds[0]);
      setTemplateB(sharedTemplateIds[0]);
    } else {
      setTemplateA(entriesA[0]?.templateId || '');
      setTemplateB(entriesB[0]?.templateId || '');
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open, appA?.id, appB?.id]);

  if (!appA || !appB) return null;

  const dataFor = (app: Application, templateId: string): Record<string, any> => {
    const data = (app.data || {}) as any;
    const fd = data.forms_data || {};
    if (fd[templateId] && typeof fd[templateId] === 'object') return fd[templateId];
    // Legacy: data itself is the single-form payload
    return data;
  };

  const versionIdFor = (app: Application, templateId: string): string | null => {
    const data = (app.data || {}) as any;
    const map = data.form_version_ids || {};
    return map[templateId] || (app as any).form_version_id || null;
  };

  const handleConfirm = () => {
    if (!templateA || !templateB) {
      toast.error('Please select a form for each submission.');
      return;
    }
    const formName = templates[templateA]?.name || templates[templateB]?.name || 'Form';
    onConfirm({
      formName,
      left: {
        id: appA.id,
        label: `${appA.application_number} (${getApplicantName(appA.applicant_id)})`,
        versionId: versionIdFor(appA, templateA),
        data: dataFor(appA, templateA),
      },
      right: {
        id: appB.id,
        label: `${appB.application_number} (${getApplicantName(appB.applicant_id)})`,
        versionId: versionIdFor(appB, templateB),
        data: dataFor(appB, templateB),
      },
    });
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-w-2xl">
        <DialogHeader>
          <DialogTitle>Compare submissions</DialogTitle>
          <DialogDescription>
            Choose which form to compare from each submission. Shared templates are listed first.
          </DialogDescription>
        </DialogHeader>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div className="space-y-2">
            <p className="text-xs font-medium text-muted-foreground">
              {appA.application_number} — {getApplicantName(appA.applicant_id)}
            </p>
            <Select value={templateA} onValueChange={setTemplateA}>
              <SelectTrigger><SelectValue placeholder="Select form" /></SelectTrigger>
              <SelectContent>
                {entriesA.map(({ templateId, versionId }) => (
                  <SelectItem key={templateId} value={templateId}>
                    {templates[templateId]?.name || 'Form'} — {versionId ? 'v' : 'no version'}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>
          <div className="space-y-2">
            <p className="text-xs font-medium text-muted-foreground">
              {appB.application_number} — {getApplicantName(appB.applicant_id)}
            </p>
            <Select value={templateB} onValueChange={setTemplateB}>
              <SelectTrigger><SelectValue placeholder="Select form" /></SelectTrigger>
              <SelectContent>
                {entriesB.map(({ templateId, versionId }) => (
                  <SelectItem key={templateId} value={templateId}>
                    {templates[templateId]?.name || 'Form'} — {versionId ? 'v' : 'no version'}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>
        </div>

        {sharedTemplateIds.length === 0 && (
          <p className="text-xs text-amber-600 dark:text-amber-400">
            These submissions don't share a common form template. Comparison may show all fields as added/removed.
          </p>
        )}

        <DialogFooter>
          <Button variant="outline" onClick={() => onOpenChange(false)}>Cancel</Button>
          <Button onClick={handleConfirm}>Open comparison</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
