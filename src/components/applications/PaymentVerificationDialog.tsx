import { formatRecordMoney } from '@/lib/money';
import { useState, useEffect, useMemo } from 'react';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogFooter, DialogDescription } from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Separator } from '@/components/ui/separator';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { toast } from 'sonner';
import { Loader2, CheckCircle, XCircle, DollarSign, FileDown } from 'lucide-react';
import { PaymentAttachments } from '@/components/payments/PaymentAttachments';
import { PaymentRemarksThread } from '@/components/payments/PaymentRemarksThread';
import { resolveApplicationFeeBreakdown, type ApplicationFeeLine } from '@/lib/applicationFeeBreakdown';
import { getApplicationCategory, getApplicationCategoryLabel } from '@/lib/applicationCategory';
import { downloadInvoiceForPayment } from '@/lib/invoice';
import { formatDateTime, formatDateOnly } from '@/lib/datetime';
import { applicationPaymentVerify } from '@/lib/applicationLifecycleGovernedOps';
import type { PaymentIssue } from '@/lib/paymentIssues';
import { confirmPaymentApproval } from '@/lib/confirmPaymentApproval';
import { PAYMENT_AWAITING_FINANCE_NOTICE, PAYMENT_STAFF_VERIFY_NOTICE, paymentAwaitingFinance, paymentStatusText } from '@/lib/paymentStatusDisplay';

/** The fields this popup shows; a list row may carry only a few of them. */
const PAYMENT_DETAIL_COLUMNS =
  'id, application_id, amount, status, currency, payment_method, transaction_ref, receipt_number, created_at, paid_at, payment_channel, offline_method, verification_status, verification_remarks, payment_date, bank_name, finance_status, finance_decided_at';

export interface PaymentInfo {
  id?: string;
  application_id?: string;
  amount: number;
  status: string;
  currency: string;
  payment_method?: string | null;
  transaction_ref?: string | null;
  receipt_number?: string | null;
  created_at?: string;
  paid_at?: string | null;
  payment_channel?: string | null;
  offline_method?: string | null;
  verification_status?: string | null;
  verification_remarks?: string | null;
  payment_date?: string | null;
  bank_name?: string | null;
  finance_status?: string | null;
  finance_decided_at?: string | null;
}


interface Props {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  payment: PaymentInfo | null;
  applicantName?: string;
  applicationNumber?: string;
  applicantId?: string;
  onVerified?: () => void;
  /** When false, hides admin-only controls (add/edit remarks, verify button) */
  isAdminView?: boolean;
  /** Application data used to derive Pre/Post-Licensee category badge */
  applicationData?: any;
  /** Review labels worked out by the payments list; shown to staff only, information only. */
  issues?: PaymentIssue[];
}

/** The payment stands even when the server could not yet create the institution; say so instead of hiding it. */
const institutionSetupProblem = (provision: unknown): string | null => {
  if (!provision || typeof provision !== 'object') return null;
  return (provision as { success?: boolean }).success === true
    ? null
    : 'Payment verified, but the institution and licence could not be created yet. Verify the payment again to retry, or contact an administrator.';
};

const normalizePaymentStatus = (status?: string | null) => {
  const normalized = (status || '').toLowerCase();
  if (['completed', 'success', 'paid'].includes(normalized)) return 'paid';
  if (['pending', 'processing', 'initiated'].includes(normalized)) return 'pending';
  if (normalized === 'failed') return 'failed';
  return normalized || 'unknown';
};

const statusVariant: Record<string, 'default' | 'secondary' | 'destructive' | 'outline'> = {
  pending: 'outline', paid: 'default', completed: 'default', success: 'default', failed: 'destructive', refunded: 'secondary',
};

export function PaymentVerificationDialog({
  open, onOpenChange, payment: paymentProp, applicantName, applicationNumber, applicantId, onVerified, isAdminView = true, applicationData, issues,
}: Props) {
  const { user } = useAuth();
  const [draftRemark, setDraftRemark] = useState('');
  const [loading, setLoading] = useState(false);
  const [offlineBusy, setOfflineBusy] = useState(false);
  const [invoiceBusy, setInvoiceBusy] = useState(false);
  const [feeComponents, setFeeComponents] = useState<ApplicationFeeLine[]>([]);
  const [stored, setStored] = useState<PaymentInfo | null>(null);

  // A caller may pass only a summary (the applications list does); the stored
  // record supplies the reference, offline declaration and verification state.
  useEffect(() => {
    const id = paymentProp?.id;
    if (!open || !id) { setStored(null); return; }
    let active = true;
    supabase.from('payments' as any).select(PAYMENT_DETAIL_COLUMNS).eq('id', id).maybeSingle()
      .then(({ data, error }) => {
        if (active && !error && data) setStored(data as unknown as PaymentInfo);
      });
    return () => { active = false; };
  }, [open, paymentProp?.id]);

  const payment = useMemo<PaymentInfo | null>(
    () => (paymentProp ? { ...paymentProp, ...(stored && stored.id === paymentProp.id ? stored : {}) } : null),
    [paymentProp, stored],
  );

  useEffect(() => {
    if (open && payment?.application_id) {
      resolveApplicationFeeBreakdown(payment.application_id).then(setFeeComponents).catch(() => setFeeComponents([]));
    } else if (!open) {
      setFeeComponents([]);
      setDraftRemark('');
    }
  }, [open, payment?.application_id]);

  const reviewOffline = async (approve: boolean) => {
    if (!payment?.id || offlineBusy) return;
    if (!approve && draftRemark.trim().length < 10) {
      toast.error('Enter a rejection reason of at least 10 characters.');
      return;
    }
    setOfflineBusy(true);
    try {
      const comment = approve ? await confirmPaymentApproval(draftRemark) : draftRemark.trim();
      if (comment === null) return;
      const { data, error } = await supabase.rpc('verify_offline_payment', {
        _payment_id: payment.id,
        _approve: approve,
        _remarks: comment || null,
        _fee_breakdown: feeComponents.length
          ? feeComponents.map((fc) => ({ label: fc.name, amount: Number(fc.amount) }))
          : null,
      });
      if (error) throw error;
      const result = data as { ok?: boolean; message?: string; provision?: unknown } | null;
      if (!result?.ok) throw new Error(result?.message || 'Could not update the payment.');

      const setupProblem = institutionSetupProblem(result.provision);
      if (setupProblem) toast.warning(setupProblem);
      else toast.success(approve ? 'Offline payment verified and invoice issued.' : 'Offline payment rejected.');
      setDraftRemark('');
      onOpenChange(false);
      onVerified?.();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Could not update the payment.');
    } finally {
      setOfflineBusy(false);
    }
  };

  const handleInvoice = async () => {
    if (!payment?.id) return;
    setInvoiceBusy(true);
    await downloadInvoiceForPayment(payment.id, { applicationNumber });
    setInvoiceBusy(false);
  };

  if (!payment) return null;

  const isOfflinePending =
    payment.payment_channel === 'offline' && payment.verification_status === 'pending';
  const awaitingFinance = paymentAwaitingFinance(payment);


  const normalizedPaymentStatus = normalizePaymentStatus(payment.status);
  const formattedAmount = formatRecordMoney(payment.amount, payment.currency);

  const handleVerify = async () => {
    if (loading) return;
    setLoading(true);
    try {
      const comment = await confirmPaymentApproval(draftRemark, true);
      if (comment === null) return;
      // 1. Insert the remark as a new entry in the thread
      if (payment.id && user) {
        const { error: remarkErr } = await supabase.from('payment_remarks' as any).insert({
          payment_id: payment.id,
          author_id: user.id,
          author_name: user.fullName || user.email || 'Admin',
          author_role: user.role || null,
          remark: comment,
        } as any);
        if (remarkErr) throw remarkErr;
      }

      // 2. Mark the payment verified via the governed operation: the verifier,
      //    timestamp, audit entry and, once the application is approved, the
      //    institution and licence are all handled by the server.
      const verified = await applicationPaymentVerify({
        payment_id: payment.application_id ? null : payment.id,
        application_id: payment.application_id ?? null,
        note: comment,
      });

      // Notification dispatch
      supabase.functions.invoke('dispatch-notification-event', {
        body: {
          event_key: 'payment.received',
          entity_type: 'payment',
          entity_id: payment.application_id || payment.id,
          payload: {
            receipt_number: payment.receipt_number || payment.transaction_ref || '',
            amount: String(payment.amount),
            currency: payment.currency,
            application_number: applicationNumber || '',
            comments: comment,
            applicant_id: applicantId,
            application_id: payment.application_id,
          },
        },
      }).catch(() => {});

      const setupProblem = institutionSetupProblem((verified as { finance_result?: { provision?: unknown } }).finance_result?.provision);
      if (setupProblem) toast.warning(setupProblem);
      else toast.success('Payment verified and notification sent to licensee.');
      setDraftRemark('');
      onOpenChange(false);
      onVerified?.();
    } catch (err: any) {
      toast.error(err.message || 'Failed to verify payment.');
    } finally {
      setLoading(false);
    }
  };

  const handleClose = () => {
    setDraftRemark('');
    onOpenChange(false);
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="sm:max-w-3xl max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2 flex-wrap">
            <DollarSign className="h-5 w-5 text-primary" />
            Payment Details
            {applicationData && (
              <Badge
                variant={getApplicationCategory(applicationData) === 'post_license' ? 'default' : 'secondary'}
                className="ml-1"
              >
                {getApplicationCategoryLabel(applicationData)} Fee
              </Badge>
            )}
          </DialogTitle>
          <DialogDescription>
            {applicationNumber
              ? (isAdminView
                ? `Review and verify payment for application ${applicationNumber}`
                : `Payment details for application ${applicationNumber}`)
              : `Review payment information${payment.transaction_ref ? ` — ${payment.transaction_ref}` : ''}`}
          </DialogDescription>
        </DialogHeader>

        <div className="space-y-4">
          {!isAdminView && awaitingFinance && (
            <div role="status" className="rounded-lg border border-primary/30 bg-primary/5 p-3 text-sm">
              {PAYMENT_AWAITING_FINANCE_NOTICE}
            </div>
          )}
          {isAdminView && awaitingFinance && (
            <div role="status" className="rounded-lg border border-primary/30 bg-primary/5 p-3 text-sm">
              {PAYMENT_STAFF_VERIFY_NOTICE}
            </div>
          )}
          {isAdminView && issues && issues.length > 0 && (
            <div role="status" className="rounded-lg border border-amber-500/50 bg-amber-50 p-3 text-sm dark:bg-amber-950/30">
              <p className="font-semibold text-amber-900 dark:text-amber-200">Check before deciding</p>
              <ul className="mt-1 space-y-1">
                {issues.map((issue) => (
                  <li key={issue.code}><span className="font-medium">{issue.label}:</span> {issue.detail}</li>
                ))}
              </ul>
            </div>
          )}
          {/* Payment Summary */}
          <div className="rounded-lg border bg-muted/30 p-4 space-y-3">
            <div className="grid grid-cols-2 gap-3 text-sm">
              {applicationNumber && (
                <div>
                  <p className="text-muted-foreground text-xs">Application</p>
                  <p className="font-mono font-medium">{applicationNumber}</p>
                </div>
              )}
              {applicantName && (
                <div>
                  <p className="text-muted-foreground text-xs">Applicant</p>
                  <p className="font-medium">{applicantName}</p>
                </div>
              )}
              <div>
                <p className="text-muted-foreground text-xs">Amount</p>
                <p className="font-semibold text-lg">{formattedAmount}</p>
              </div>
              <div>
                <p className="text-muted-foreground text-xs">Status</p>
                <Badge variant={(statusVariant[normalizedPaymentStatus] || 'outline') as any} className="mt-1">
                  {paymentStatusText(payment.status)}
                </Badge>
              </div>
              <div>
                <p className="text-muted-foreground text-xs">Payment Method</p>
                <p className="text-sm capitalize">{payment.payment_method?.replace('_', ' ') || '—'}</p>
              </div>
              <div>
                <p className="text-muted-foreground text-xs">Transaction Ref</p>
                <p className="font-mono text-sm">{payment.transaction_ref || '—'}</p>
              </div>
              {payment.receipt_number && (
                <div>
                  <p className="text-muted-foreground text-xs">Receipt #</p>
                  <p className="font-mono text-sm">{payment.receipt_number}</p>
                </div>
              )}
              {payment.created_at && (
                <div>
                  <p className="text-muted-foreground text-xs">Payment Date</p>
                  <p className="text-sm">{formatDateOnly(payment.created_at)}</p>
                </div>
              )}
              {payment.finance_status === 'verified' && (
                <div>
                  <p className="text-muted-foreground text-xs">Finance verification</p>
                  <p className="text-sm">
                    Verified{payment.finance_decided_at ? ` on ${formatDateOnly(payment.finance_decided_at)}` : ''}
                  </p>
                </div>
              )}
              {payment.paid_at && (
                <div>
                  <p className="text-muted-foreground text-xs">Paid At</p>
                  <p className="text-sm">{formatDateTime(payment.paid_at)}</p>
                </div>
              )}
            </div>

            {feeComponents.length > 0 && (
              <>
                <Separator className="my-3" />
                <div>
                  <h4 className="text-sm font-medium mb-2">Fee Breakdown</h4>
                  <div className="space-y-1.5">
                    {feeComponents.map((fc) => (
                      <div key={fc.id} className="flex justify-between text-sm">
                        <span className="text-muted-foreground">{fc.name}</span>
                        <span className="font-mono">{payment.currency} {Number(fc.amount).toFixed(2)}</span>
                      </div>
                    ))}
                    <Separator />
                    <div className="flex justify-between font-semibold text-sm">
                      <span>Total</span>
                      <span className="font-mono">{formattedAmount}</span>
                    </div>
                  </div>
                </div>
              </>
            )}
          </div>

          {/* Offline payment declaration */}
          {payment.payment_channel === 'offline' && (
            <div className="rounded-lg border border-amber-200 bg-amber-50 p-4 space-y-3 text-sm dark:border-amber-900/40 dark:bg-amber-950/30">
              <div className="flex items-center justify-between gap-2">
                <p className="font-semibold text-amber-900 dark:text-amber-200">Offline payment declaration</p>
                <Badge variant="outline" className="capitalize">
                  {payment.verification_status || 'pending'}
                </Badge>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <p className="text-xs text-muted-foreground">Offline method</p>
                  <p className="capitalize">{(payment.offline_method || '—').replace(/_/g, ' ')}</p>
                </div>
                <div>
                  <p className="text-xs text-muted-foreground">Declared payment date</p>
                  <p>{payment.payment_date ? formatDateTime(payment.payment_date) : '—'}</p>
                </div>
                <div>
                  <p className="text-xs text-muted-foreground">Bank / institution</p>
                  <p>{payment.bank_name || '—'}</p>
                </div>
                <div>
                  <p className="text-xs text-muted-foreground">Applicant remarks</p>
                  <p>{payment.verification_remarks || '—'}</p>
                </div>
              </div>
              {isOfflinePending && (
                <p className="text-xs text-amber-800 dark:text-amber-300">
                  Review the attached proof of payment below, then approve or reject. A rejection
                  requires a reason of at least 10 characters entered in the remarks above.
                </p>
              )}
            </div>
          )}

          {/* Admin Remarks Thread */}
          {payment.id && (
            <>
              <Separator />
              <PaymentRemarksThread
                paymentId={payment.id}
                isAdminView={isAdminView}
                draft={isAdminView && normalizedPaymentStatus !== 'paid' ? draftRemark : undefined}
                onDraftChange={isAdminView && normalizedPaymentStatus !== 'paid' ? setDraftRemark : undefined}
              />
            </>
          )}

           {/* Attachments from licensee/user */}
           {payment.id && (
             <>
               <Separator />
               <PaymentAttachments paymentId={payment.id} readOnly={isAdminView} />
             </>
           )}
        </div>

        <DialogFooter className="gap-2 sm:gap-0">
          {normalizedPaymentStatus === 'paid' && payment.id && (
            <Button variant="outline" onClick={handleInvoice} disabled={invoiceBusy}>
              {invoiceBusy
                ? <Loader2 className="h-4 w-4 mr-1.5 animate-spin" />
                : <FileDown className="h-4 w-4 mr-1.5" />}
              Download invoice
            </Button>
          )}
          {isAdminView && isOfflinePending ? (
            <>
              <Button data-rbac="application_management.edit" variant="outline" onClick={() => reviewOffline(false)} disabled={offlineBusy}>
                <XCircle className="h-4 w-4 mr-1.5" />
                Reject payment
              </Button>
              <Button data-rbac="application_management.edit" onClick={() => reviewOffline(true)} disabled={offlineBusy}>
                {offlineBusy ? <Loader2 className="h-4 w-4 mr-1.5 animate-spin" /> : <CheckCircle className="h-4 w-4 mr-1.5" />}
                Verify & issue invoice
              </Button>
            </>
          ) : isAdminView && normalizedPaymentStatus !== 'paid' ? (
            <>
              <Button variant="outline" onClick={handleClose} disabled={loading}>
                <XCircle className="h-4 w-4 mr-1.5" />
                Cancel
              </Button>
              <Button data-rbac="application_management.edit" onClick={handleVerify} disabled={loading}>
                {loading ? <Loader2 className="h-4 w-4 mr-1.5 animate-spin" /> : <CheckCircle className="h-4 w-4 mr-1.5" />}
                Received & Verify
              </Button>
            </>
          ) : (
            <Button variant="outline" onClick={handleClose}>
              Close
            </Button>
          )}
        </DialogFooter>

      </DialogContent>
    </Dialog>
  );
}
