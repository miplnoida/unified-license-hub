import { formatDateOnly } from '@/lib/datetime';
import { paymentStatusText } from '@/lib/paymentStatusDisplay';
import { formatBaseMoney, formatRecordMoney } from '@/lib/money';
import { paymentStats } from '@/lib/paymentStats';
import { useGovernedCurrencies } from '@/hooks/useGovernedCurrencies';
import { useState, useEffect } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Tooltip, TooltipContent, TooltipTrigger } from '@/components/ui/tooltip';
import { Portal as TooltipPortal } from '@radix-ui/react-tooltip';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Dialog, DialogContent, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Tabs, TabsContent } from '@/components/ui/tabs';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { usePpoc } from '@/contexts/PpocContext';
import { useEffectivePortalContext } from '@/hooks/useEffectivePortalContext';
import { toast } from 'sonner';
import { REFUND_STATUS_LABELS, RefundStatus } from '@/types/platform';
import { PaymentVerificationDialog } from '@/components/applications/PaymentVerificationDialog';
import { Search, Loader2, RotateCcw, FileText, DollarSign, CheckCircle, Clock, XCircle, Eye, ExternalLink, ShieldCheck } from 'lucide-react';
import { RowActionsMenu } from '@/components/common/RowActionsMenu';
import { getApplicationCategory, getApplicationCategoryLabel } from '@/lib/applicationCategory';
import { loadVisibleApplications } from '@/lib/visibleApplications';
import { loadPaymentApplicationLabels, type PaymentApplicationLabel } from '@/lib/paymentApplicationLabels';
import { paymentRefundDecide } from '@/lib/applicationLifecycleGovernedOps';
import { classifyPaymentIssues, parsePaymentListView, paymentAwaitsVerification, type PaymentIssue } from '@/lib/paymentIssues';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';

interface ApplicationLite {
  id: string;
  application_number: string | null;
  license_type: string | null;
  applicant_id: string | null;
  data: any;
  /** Finance may see who paid without being able to open the application. */
  labelOnly?: boolean;
}

interface ProfileLite {
  id: string;
  full_name: string | null;
  entity_name: string | null;
  source?: 'profile' | 'pre_license';
}

interface Payment {
  id: string;
  application_id: string | null;
  amount: number;
  currency: string;
  status: string;
  payment_method: string | null;
  transaction_ref: string | null;
  receipt_number: string | null;
  paid_at: string | null;
  created_at: string;
  user_id: string;
  payment_channel?: string | null;
  verification_status?: string | null;
  issues?: PaymentIssue[];
  application?: ApplicationLite | null;
  applicant?: ProfileLite | null;
}

interface PaymentReceipt {
  id: string;
  payment_id: string;
  receipt_number: string;
  issued_to_name: string;
  issued_to_email: string | null;
  amount: number;
  currency: string;
  fee_breakdown: any[];
  issued_at: string;
  voided_at: string | null;
  voided_reason: string | null;
}

interface Refund {
  id: string;
  payment_id: string;
  amount: number;
  reason: string;
  status: RefundStatus;
  requested_by: string;
  approved_by: string | null;
  processed_at: string | null;
  refund_method: string | null;
  refund_reference: string | null;
  notes: string | null;
  created_at: string;
}

const statusVariant: Record<string, 'default' | 'secondary' | 'destructive' | 'outline'> = {
  pending: 'outline', completed: 'default', failed: 'destructive', refunded: 'secondary',
};

// Bound long values without losing the full text on pointer or keyboard focus.
function PaymentTableValue({ value, width = 'w-[180px]' }: { value: string; width?: string }) {
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <span tabIndex={0} className={`block truncate ${width} rounded-sm focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring`}>
          {value}
        </span>
      </TooltipTrigger>
      <TooltipPortal>
        <TooltipContent className="max-w-[320px] break-words [overflow-wrap:anywhere]">{value}</TooltipContent>
      </TooltipPortal>
    </Tooltip>
  );
}

export default function PaymentHistory() {
  const { user } = useAuth();
  // Re-draws the totals once the currency symbols and base currency are known.
  useGovernedCurrencies();
  const portalContext = useEffectivePortalContext();
  const { resolvedLicenseeId } = usePpoc();
  const navigate = useNavigate();
  const isAdmin = !!user && !portalContext.loading && portalContext.isInternal;
  const isPreLicensee = !!user && !portalContext.loading && portalContext.isPreLicensee;
  const [payments, setPayments] = useState<Payment[]>([]);
  const [receipts, setReceipts] = useState<PaymentReceipt[]>([]);
  const [refunds, setRefunds] = useState<Refund[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [activeTab, setActiveTab] = useState('payments');

  // Detail dialog
  const [detailDialogOpen, setDetailDialogOpen] = useState(false);
  const [selectedPayment, setSelectedPayment] = useState<Payment | null>(null);


  // Receipt dialog
  const [receiptDialogOpen, setReceiptDialogOpen] = useState(false);
  const [selectedReceipt, setSelectedReceipt] = useState<PaymentReceipt | null>(null);

  useEffect(() => { loadAll(); }, [resolvedLicenseeId, isAdmin]);

  const loadAll = async () => {
    setLoading(true);
    try {
      const [paymentsRes, receiptsRes, refundsRes] = await Promise.all([
        supabase.from('payments' as any).select('*').order('created_at', { ascending: false }),
        supabase.from('payment_receipts' as any).select('*').order('issued_at', { ascending: false }),
        supabase.from('refunds' as any).select('*').order('created_at', { ascending: false }),
      ]);
      if (!receiptsRes.error) setReceipts((receiptsRes.data || []) as any);
      if (!refundsRes.error) setRefunds((refundsRes.data || []) as any);

      if (paymentsRes.error) {
        toast.error(paymentsRes.error.message);
        setPayments([]);
        return;
      }

      // Only run the internal visible-applications RPC when we actually have
      // an internal or licensee-scoped context. Pure external applicants
      // hit a permission error on that RPC — RLS on `payments` already
      // scopes rows for them, so we rely on user_id ownership instead.
      const needsVisibleAppLookup = isAdmin || !!resolvedLicenseeId;
      let visibleAppIds: Set<string> | null = null;
      if (needsVisibleAppLookup) {
        try {
          const visibleApps = isAdmin ? [] : await loadVisibleApplications({ licenseeId: resolvedLicenseeId });
          visibleAppIds = new Set(visibleApps.map((app) => app.id));
        } catch (err: any) {
          // Non-fatal — fall back to user_id ownership filtering.
          visibleAppIds = new Set();
        }
      }

      const rawPayments = ((paymentsRes.data || []) as any[]).filter((payment: any) => {
        if (isAdmin) return true;
        if (visibleAppIds && payment.application_id) return visibleAppIds.has(payment.application_id);
        return payment.user_id === user?.id;
      });

      const appIds = Array.from(new Set(rawPayments.map(p => p.application_id).filter(Boolean)));
      const appsMap: Record<string, ApplicationLite> = {};
      const profilesMap: Record<string, ProfileLite> = {};

      if (appIds.length > 0) {
        // Applications are RLS-scoped — this is safe for applicants too.
        const { data: apps } = await supabase
          .from('applications' as any)
          .select('id, application_number, license_type, applicant_id, data')
          .in('id', appIds);
        (apps || []).forEach((a: any) => { appsMap[a.id] = a; });

        const applicantIds = Array.from(new Set((apps || []).map((a: any) => a.applicant_id).filter(Boolean)));
        if (applicantIds.length > 0) {
          const [profilesRes, preRes] = await Promise.all([
            supabase.from('profiles' as any).select('id, full_name, entity_name').in('id', applicantIds),
            supabase.from('pre_license_users' as any).select('id, full_name, entity_name').in('id', applicantIds),
          ]);
          (profilesRes.data || []).forEach((p: any) => { profilesMap[p.id] = { ...p, source: 'profile' }; });
          (preRes.data || []).forEach((p: any) => { profilesMap[p.id] = { ...p, source: 'pre_license' }; });
        }
      }

      // Applications this person cannot open: the server names them for payments they may verify.
      let labels: Record<string, PaymentApplicationLabel> = {};
      const unnamed = isAdmin ? rawPayments.filter(p => p.application_id && !appsMap[p.application_id]).map(p => p.id) : [];
      if (unnamed.length > 0) {
        try { labels = await loadPaymentApplicationLabels(unnamed); }
        catch { toast.error('Application details could not be loaded for some payments. Refresh to try again.'); }
      }

      // Staff only: fee due and proof counts feed the review labels. A failed
      // read leaves the value unknown, which shows no label rather than a wrong one.
      const feeByApp: Record<string, { total: number; currency: string | null }> = {};
      let proofCounts: Record<string, number> | null = null;
      if (isAdmin && rawPayments.length > 0) {
        const paymentIds = rawPayments.map(p => p.id);
        const [feeRes, proofRes] = await Promise.all([
          appIds.length > 0
            ? supabase.from('fee_assessments' as any).select('application_id, assessed_total, currency, assessed_at').in('application_id', appIds).is('superseded_at', null).order('assessed_at', { ascending: true })
            : Promise.resolve({ data: [], error: null } as any),
          supabase.from('payment_attachments' as any).select('payment_id').in('payment_id', paymentIds),
        ]);
        if (!feeRes.error) {
          (feeRes.data || []).forEach((f: any) => {
            if (f.application_id && f.assessed_total !== null) feeByApp[f.application_id] = { total: Number(f.assessed_total), currency: f.currency ?? null };
          });
        }
        if (!proofRes.error) {
          proofCounts = {};
          (proofRes.data || []).forEach((a: any) => { proofCounts![a.payment_id] = (proofCounts![a.payment_id] || 0) + 1; });
        }
      }

      const enriched = rawPayments.map(p => {
        const label = labels[p.id];
        const app = p.application_id
          ? appsMap[p.application_id] || (label ? { id: p.application_id, application_number: label.application_number, license_type: label.license_type, applicant_id: null, data: { applicant_name: label.applicant_name }, labelOnly: true } : null)
          : null;
        const applicant = app?.applicant_id ? profilesMap[app.applicant_id] : null;
        const fee = p.application_id ? feeByApp[p.application_id] : undefined;
        const issues = isAdmin
          ? classifyPaymentIssues(p, {
              feeDue: fee ? fee.total : null,
              feeCurrency: fee?.currency,
              siblings: rawPayments,
              proofCount: proofCounts ? (proofCounts[p.id] || 0) : null,
              formatMoney: (amount, currency) => formatRecordMoney(amount, currency || p.currency),
            })
          : [];
        return { ...p, application: app || null, applicant: applicant || null, issues };
      });
      setPayments(enriched as any);
    } catch (err: any) {
      toast.error(err?.message || 'Failed to load payments');
    } finally {
      setLoading(false);
    }
  };

  const [searchParams, setSearchParams] = useSearchParams();
  // Status query param drives drill-down from the supervisory dashboard.
  // Accepted values map to underlying payment statuses:
  //   ?status=pending     → pending / awaiting_verification (outstanding fees)
  //   ?status=paid        → paid / completed / verified
  //   ?status=failed      → failed / rejected
  //   ?status=<specific>  → exact match
  const statusParam = searchParams.get('status');
  const statusBuckets: Record<string, string[]> = {
    pending: ['pending', 'awaiting_verification', 'processing', 'initiated'],
    paid: ['paid', 'completed', 'verified', 'success'],
    failed: ['failed', 'rejected'],
  };
  const listView = isAdmin ? parsePaymentListView(searchParams.get('view')) : 'all';
  const setListView = (value: string) => {
    const next = new URLSearchParams(searchParams);
    if (value === 'all') next.delete('view'); else next.set('view', value);
    setSearchParams(next, { replace: true });
  };
  const attentionCount = payments.filter(p => (p.issues?.length || 0) > 0).length;
  // Applicant Name = the originally registered pre-licensee / temp user who filed the application.
  // Order: pre_license_users.full_name → profiles.full_name → application data applicant_name → '-'.
  // Never use payment payer / gateway name here.
  const getApplicantName = (p: Payment) =>
    p.applicant?.full_name
    || (p.application?.data?.applicant_name as string)
    || (p.application?.data?.primary_user?.full_name as string)
    || '-';
  const filtered = payments.filter(p => {
    if (listView === 'attention' && !(p.issues?.length)) return false;
    if (listView === 'awaiting' && !paymentAwaitsVerification(p)) return false;
    if (statusParam) {
      const bucket = statusBuckets[statusParam];
      const ok = bucket ? bucket.includes((p.status || '').toLowerCase()) : (p.status || '').toLowerCase() === statusParam.toLowerCase();
      if (!ok) return false;
    }
    if (!search) return true;
    const q = search.toLowerCase();
    return (p.transaction_ref?.toLowerCase().includes(q) ||
            p.receipt_number?.toLowerCase().includes(q) ||
            p.status.toLowerCase().includes(q) ||
            p.application?.application_number?.toLowerCase().includes(q) ||
            getApplicantName(p).toLowerCase().includes(q) ||
            p.applicant?.entity_name?.toLowerCase().includes(q));
  });

  const getSectorCategory = (p: Payment) => {
    const d = p.application?.data || {};
    const sector = d.sector || d.sector_name;
    const category = d.category || d.category_name || d.sub_sector;
    if (sector && category) return `${sector} / ${category}`;
    return sector || category || '-';
  };

  const openDetailDialog = (payment: Payment) => {
    setSelectedPayment(payment);
    // Defer opening so the dropdown menu has time to fully unmount,
    // otherwise Radix leaves `pointer-events: none` on <body>.
    setTimeout(() => setDetailDialogOpen(true), 0);
  };

  const handleDetailDialogOpenChange = (open: boolean) => {
    setDetailDialogOpen(open);
    if (!open) {
      // Defensive cleanup: restore body styles Radix may have left behind
      // when a dialog opens from inside a DropdownMenuItem.
      requestAnimationFrame(() => {
        document.body.style.pointerEvents = '';
        document.body.style.overflow = '';
      });
      setTimeout(() => setSelectedPayment(null), 200);
    }
  };

  const handleApproveRefund = async (refund: Refund, action: 'approved' | 'rejected') => {
    if (!user) return;
    const { default: Swal } = await import('sweetalert2');
    const { value: reason, isConfirmed } = await Swal.fire({
      title: action === 'approved' ? 'Approve refund' : 'Reject refund',
      input: 'textarea',
      inputLabel: 'Reason for this decision (minimum 10 characters)',
      inputValidator: (v) =>
        (v || '').trim().length < 10 ? 'Please provide at least 10 characters.' : null,
      showCancelButton: true,
      confirmButtonText: action === 'approved' ? 'Approve' : 'Reject',
    });
    if (!isConfirmed || !reason) return;
    try {
      // Governed: approver, timestamps, payment reversal and audit are server-side.
      await paymentRefundDecide({ refund_id: refund.id, decision: action, reason: reason.trim() });
    } catch (e: any) {
      toast.error(e?.message || 'Could not record the refund decision');
      return;
    }
    toast.success(`Refund ${action}`); loadAll();
  };


  const viewReceipt = (receipt: PaymentReceipt) => {
    setSelectedReceipt(receipt);
    setReceiptDialogOpen(true);
  };

  const stats = paymentStats(payments, refunds);

  const paymentRefunds = selectedPayment ? refunds.filter(r => r.payment_id === selectedPayment.id) : [];

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader title="Payments & Receipts" description="Manage payments, receipts, and refunds" helpSurface="fees-payments" />

        {!isPreLicensee ? (
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          <Card><CardContent className="pt-6 flex items-center gap-3">
            <div className="p-2 rounded-lg bg-primary/10"><DollarSign className="h-5 w-5 text-primary" /></div>
            <div><p className="text-2xl font-bold">{payments.length}</p><p className="text-sm text-muted-foreground">Total Payments</p></div>
          </CardContent></Card>
          <Card><CardContent className="pt-6 flex items-center gap-3">
            <div className="p-2 rounded-lg bg-green-500/10"><CheckCircle className="h-5 w-5 text-green-600" /></div>
            <div><p className="text-2xl font-bold">{stats.collected}</p><p className="text-sm text-muted-foreground">Collected</p></div>
          </CardContent></Card>
          <Card><CardContent className="pt-6 flex items-center gap-3">
            <div className="p-2 rounded-lg bg-yellow-500/10"><Clock className="h-5 w-5 text-yellow-600" /></div>
            <div><p className="text-2xl font-bold">{stats.pending}</p><p className="text-sm text-muted-foreground">Pending</p></div>
          </CardContent></Card>
          <Card><CardContent className="pt-6 flex items-center gap-3">
            <div className="p-2 rounded-lg bg-red-500/10"><RotateCcw className="h-5 w-5 text-red-600" /></div>
            <div><p className="text-2xl font-bold">{stats.refunded}</p><p className="text-sm text-muted-foreground">Refunded</p></div>
          </CardContent></Card>
        </div>
        ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <Card><CardContent className="pt-6 flex items-center gap-3">
            <div className="p-2 rounded-lg bg-primary/10"><DollarSign className="h-5 w-5 text-primary" /></div>
            <div>
              <p className="text-2xl font-bold">{payments.length}</p>
              <p className="text-sm text-muted-foreground">My Payments</p>
            </div>
          </CardContent></Card>
          <Card><CardContent className="pt-6 flex items-center gap-3">
            <div className="p-2 rounded-lg bg-green-500/10"><CheckCircle className="h-5 w-5 text-green-600" /></div>
            <div>
              <p className="text-2xl font-bold">{stats.collected}</p>
              <p className="text-sm text-muted-foreground">Total Paid</p>
            </div>
          </CardContent></Card>
        </div>
        )}

        <Tabs value={activeTab} onValueChange={setActiveTab}>

          <TabsContent value="payments" className="space-y-4">
            <Card>
              <CardContent className="pt-6">
                <div className="flex flex-wrap items-center gap-3">
                  <div className="relative w-full max-w-sm">
                    <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
                    <Input placeholder="Search by reference, application no, applicant..." className="pl-10" value={search} onChange={e => setSearch(e.target.value)} />
                  </div>
                  {isAdmin && (
                    <Select value={listView} onValueChange={setListView}>
                      <SelectTrigger className="w-[230px]" aria-label="Show payments"><SelectValue /></SelectTrigger>
                      <SelectContent>
                        <SelectItem value="all">All payments</SelectItem>
                        <SelectItem value="attention">Needs attention ({attentionCount})</SelectItem>
                        <SelectItem value="awaiting">Awaiting verification</SelectItem>
                      </SelectContent>
                    </Select>
                  )}
                </div>
              </CardContent>
            </Card>
            <Card>
              <CardContent className="p-0">
                {loading ? (
                  <div className="flex items-center justify-center py-12"><Loader2 className="h-6 w-6 animate-spin text-muted-foreground" /></div>
                ) : (
                  <div className="overflow-x-auto">
                  <Table>
                    <TableHeader>
                      <TableRow>
                        <TableHead>Date</TableHead>
                        <TableHead>Application No</TableHead>
                        <TableHead>Type</TableHead>
                        <TableHead>Applicant</TableHead>
                        <TableHead>License Type</TableHead>
                        <TableHead>Sector / Category</TableHead>
                        <TableHead>Amount</TableHead>
                        <TableHead>Status</TableHead>
                        <TableHead>Method</TableHead>
                        <TableHead>Reference</TableHead>
                        <TableHead className="text-right">Actions</TableHead>
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {filtered.length === 0 ? (
                        <TableRow><TableCell colSpan={11} className="text-center py-8 text-muted-foreground">No payments found</TableCell></TableRow>
                      ) : filtered.map(p => {
                        const appNo = p.application?.application_number || (p.application_id ? p.application_id.slice(0, 8) : null);
                        const hasApp = !!p.application_id && !!p.application && !p.application.labelOnly;
                        const category = hasApp ? getApplicationCategory(p.application?.data) : null;
                        return (
                        <TableRow key={p.id}>
                          <TableCell className="text-sm whitespace-nowrap">{formatDateOnly(p.created_at)}</TableCell>
                          <TableCell className="font-mono text-sm whitespace-nowrap">{appNo || <span className="text-muted-foreground italic">Not linked</span>}</TableCell>
                          <TableCell>
                            {category ? (
                              <Badge variant={category === 'post_license' ? 'default' : 'secondary'} className="text-xs whitespace-nowrap">
                                {getApplicationCategoryLabel(p.application?.data)}
                              </Badge>
                            ) : <span className="text-muted-foreground text-xs">—</span>}
                          </TableCell>
                          <TableCell className="text-sm"><PaymentTableValue value={getApplicantName(p)} /></TableCell>
                          <TableCell className="text-sm"><PaymentTableValue value={p.application?.license_type || '-'} width="w-[200px]" /></TableCell>
                          <TableCell className="text-sm"><PaymentTableValue value={getSectorCategory(p)} /></TableCell>
                          <TableCell className="font-mono whitespace-nowrap">{formatRecordMoney(p.amount, p.currency)}</TableCell>
                          <TableCell>
                            <Badge variant={statusVariant[p.status] || 'outline'} className="whitespace-nowrap">{paymentStatusText(p.status)}</Badge>
                            {isAdmin && (p.issues?.length || 0) > 0 && (
                              <div className="mt-1 flex flex-wrap gap-1" data-testid="payment-issues">
                                {p.issues!.map(issue => (
                                  <Badge key={issue.code} variant={issue.code === 'failed' ? 'destructive' : 'outline'} title={issue.detail} className="whitespace-nowrap border-amber-500/60 text-xs font-normal">
                                    {issue.label}
                                  </Badge>
                                ))}
                              </div>
                            )}
                          </TableCell>
                          <TableCell className="text-sm text-muted-foreground capitalize whitespace-nowrap">{p.payment_method?.replace('_', ' ') || '—'}</TableCell>
                          <TableCell className="text-sm font-mono"><PaymentTableValue value={p.transaction_ref || '—'} width="w-[160px]" /></TableCell>
                          <TableCell className="text-right whitespace-nowrap">
                            <RowActionsMenu actions={[
                              { label: isAdmin ? 'Verify' : 'View', icon: isAdmin ? ShieldCheck : Eye, onClick: () => openDetailDialog(p) },
                              { label: 'View Application', icon: ExternalLink, onClick: () => hasApp && navigate(`/applications/${p.application_id}`), disabled: !hasApp },
                            ]} />
                          </TableCell>
                        </TableRow>
                        );
                      })}
                    </TableBody>
                  </Table>
                  </div>
                )}
              </CardContent>
            </Card>
          </TabsContent>

          <TabsContent value="receipts" className="space-y-4">
            <Card>
              <CardContent className="p-0">
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Receipt #</TableHead>
                      <TableHead>Issued To</TableHead>
                      <TableHead>Amount</TableHead>
                      <TableHead>Issued At</TableHead>
                      <TableHead>Status</TableHead>
                      <TableHead className="text-right">Actions</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {receipts.length === 0 ? (
                      <TableRow><TableCell colSpan={6} className="text-center py-8 text-muted-foreground">No receipts generated</TableCell></TableRow>
                    ) : receipts.map(r => (
                      <TableRow key={r.id}>
                        <TableCell className="font-mono font-medium">{r.receipt_number}</TableCell>
                        <TableCell>{r.issued_to_name}</TableCell>
                        <TableCell className="font-mono">{formatRecordMoney(r.amount, r.currency)}</TableCell>
                        <TableCell className="text-sm">{formatDateOnly(r.issued_at)}</TableCell>
                        <TableCell><Badge variant={r.voided_at ? 'destructive' : 'default'}>{r.voided_at ? 'Voided' : 'Valid'}</Badge></TableCell>
                        <TableCell className="text-right">
                          <Button variant="ghost" size="sm" onClick={() => viewReceipt(r)}><FileText className="h-3 w-3 mr-1" />View</Button>
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </CardContent>
            </Card>
          </TabsContent>

          <TabsContent value="refunds" className="space-y-4">
            <Card>
              <CardContent className="p-0">
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Date</TableHead>
                      <TableHead>Amount</TableHead>
                      <TableHead>Reason</TableHead>
                      <TableHead>Status</TableHead>
                      <TableHead>Method</TableHead>
                      <TableHead className="text-right">Actions</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {refunds.length === 0 ? (
                      <TableRow><TableCell colSpan={6} className="text-center py-8 text-muted-foreground">No refunds</TableCell></TableRow>
                    ) : refunds.map(r => (
                      <TableRow key={r.id}>
                        <TableCell className="text-sm">{formatDateOnly(r.created_at)}</TableCell>
                        <TableCell className="font-mono">{formatBaseMoney(r.amount)}</TableCell>
                        <TableCell className="text-sm max-w-[200px] truncate">{r.reason}</TableCell>
                        <TableCell>
                          <Badge variant={r.status === 'processed' ? 'default' : r.status === 'rejected' ? 'destructive' : 'outline'} className="capitalize">
                            {REFUND_STATUS_LABELS[r.status] || r.status}
                          </Badge>
                        </TableCell>
                        <TableCell className="text-sm text-muted-foreground capitalize">{r.refund_method?.replace('_', ' ') || '—'}</TableCell>
                        <TableCell className="text-right">
                          <RowActionsMenu actions={[
                            { label: 'Approve', icon: CheckCircle, onClick: () => handleApproveRefund(r, 'approved'), hidden: !(r.status === 'pending' && isAdmin) },
                            { label: 'Reject', icon: XCircle, onClick: () => handleApproveRefund(r, 'rejected'), destructive: true, hidden: !(r.status === 'pending' && isAdmin), separator: true },
                          ]} />
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </CardContent>
            </Card>
          </TabsContent>
        </Tabs>
      </div>

      <PaymentVerificationDialog
        open={detailDialogOpen}
        onOpenChange={handleDetailDialogOpenChange}
        payment={selectedPayment}
        isAdminView={!!isAdmin}
        applicationNumber={selectedPayment?.application?.application_number || undefined}
        applicantName={selectedPayment ? getApplicantName(selectedPayment) : undefined}
        applicationData={selectedPayment?.application?.data}
        issues={selectedPayment?.issues}
        onVerified={loadAll}
      />


      {/* Receipt View Dialog */}
      <Dialog open={receiptDialogOpen} onOpenChange={setReceiptDialogOpen}>
        <DialogContent>
          <DialogHeader><DialogTitle>Payment Receipt</DialogTitle></DialogHeader>
          {selectedReceipt && (
            <div className="space-y-4">
              <div className="border rounded-lg p-6 space-y-4">
                <div className="text-center border-b pb-4">
                  <h3 className="text-lg font-bold">PAYMENT RECEIPT</h3>
                  <p className="font-mono text-primary">{selectedReceipt.receipt_number}</p>
                </div>
                <div className="grid grid-cols-2 gap-4 text-sm">
                  <div><span className="text-muted-foreground">Issued To:</span><p className="font-medium">{selectedReceipt.issued_to_name}</p></div>
                  <div><span className="text-muted-foreground">Email:</span><p className="font-medium">{selectedReceipt.issued_to_email || '—'}</p></div>
                  <div><span className="text-muted-foreground">Amount:</span><p className="font-mono font-bold text-lg">{formatRecordMoney(selectedReceipt.amount, selectedReceipt.currency)}</p></div>
                  <div><span className="text-muted-foreground">Date:</span><p className="font-medium">{formatDateOnly(selectedReceipt.issued_at)}</p></div>
                </div>
                {selectedReceipt.fee_breakdown && selectedReceipt.fee_breakdown.length > 0 && (
                  <div className="border-t pt-3">
                    <p className="text-sm font-medium mb-2">Fee Breakdown</p>
                    {selectedReceipt.fee_breakdown.map((item: any, i: number) => (
                      <div key={i} className="flex justify-between text-sm">
                        <span>{item.name}</span>
                        <span className="font-mono">{selectedReceipt.currency} {Number(item.amount).toFixed(2)}</span>
                      </div>
                    ))}
                  </div>
                )}
                {selectedReceipt.voided_at && (
                  <div className="border-t pt-3 text-destructive text-sm">
                    <p className="font-bold">VOIDED</p>
                    <p>{selectedReceipt.voided_reason}</p>
                  </div>
                )}
              </div>
            </div>
          )}
        </DialogContent>
      </Dialog>
    </DashboardLayout>
  );
}
