import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { AlertCircle, Banknote, CheckCircle2, Clock, CreditCard, Loader2, Paperclip, RefreshCw } from 'lucide-react';
import { toast } from 'sonner';
import { Button } from '@/components/ui/button';
import { supabase } from '@/integrations/supabase/client';
import { OfflinePaymentDialog, OFFLINE_METHODS } from '@/components/payments/OfflinePaymentDialog';
import {
  ensureFeeAssessment, feeErrorMessage, fetchFeeAssessmentPreview, fetchFeeAssessmentState, money,
} from '@/lib/fees/assessmentClient';
import {
  resolvePaymentStep, type PaymentStateSummary, type PaymentStepDecision,
} from '@/lib/applicationPaymentStep';

interface PaymentStepData {
  state: PaymentStateSummary;
  currency: string | null;
}

/** Server payment summary and fee currency for one application. */
export function useApplicationPaymentStep(applicationId: string | null, enabled: boolean) {
  return useQuery<PaymentStepData>({
    queryKey: ['application-payment-step', applicationId],
    enabled: !!applicationId && enabled,
    staleTime: 0,
    queryFn: async () => {
      const { data, error } = await (supabase as any).rpc('payment_state', { _application_id: applicationId });
      if (error) throw new Error(error.message);
      const state = (data || {}) as PaymentStateSummary;
      let currency: string | null = state.attempt?.currency || null;
      try {
        const assessment = await fetchFeeAssessmentState(applicationId as string);
        currency = assessment.found
          ? assessment.currency || currency
          : (await fetchFeeAssessmentPreview(applicationId as string)).currency || currency;
      } catch {
        // The currency is presentation only; the amount payable stays with the server.
      }
      return { state, currency };
    },
  });
}

interface Props {
  applicationId: string;
  decision: PaymentStepDecision;
  state: PaymentStateSummary | null | undefined;
  currency: string | null;
  loading: boolean;
  onRefresh: () => void;
  /** Starts an online checkout. Without it the online option is shown as unavailable. */
  onPayOnline?: () => void;
  /** An offline declaration was accepted; the applicant should move on to submission. */
  onDeclared?: () => void;
}

const methodLabel = (value?: string | null) =>
  OFFLINE_METHODS.find((m) => m.value === value)?.label || 'Offline payment';

/**
 * The applicant's choice of how to pay, and what happened to the payment they
 * chose. One mode per attempt: once an attempt is saved the choice is replaced
 * by that attempt's status.
 */
export function ApplicationPaymentStep({
  applicationId, decision, state, currency, loading, onRefresh, onPayOnline, onDeclared,
}: Props) {
  const [offlineOpen, setOfflineOpen] = useState(false);
  const [resumeId, setResumeId] = useState<string | null>(null);
  const [opening, setOpening] = useState(false);
  const attempt = state?.attempt || null;
  const amountText = attempt ? money(attempt.amount, attempt.currency || currency) : '';

  const openOffline = async (resumePaymentId: string | null) => {
    setOpening(true);
    try {
      // The fee record must exist before the offline form can read the amount due.
      if (!resumePaymentId) await ensureFeeAssessment(applicationId, 'Applicant entered the payment step');
      setResumeId(resumePaymentId);
      setOfflineOpen(true);
    } catch (e) {
      toast.error(feeErrorMessage(e));
    } finally {
      setOpening(false);
    }
  };

  const body = (() => {
  if (loading) {
    return (
      <div className="flex items-center justify-center gap-2 py-6 text-sm text-muted-foreground">
        <Loader2 className="h-4 w-4 animate-spin" /> Reading payment status…
      </div>
    );
  }

  if (decision.view === 'unavailable') {
    return (
      <div className="rounded-lg border border-amber-200 bg-amber-50/50 p-6 text-center space-y-3">
        <AlertCircle className="h-8 w-8 text-amber-600 mx-auto" />
        <h3 className="font-semibold text-amber-900">Payment status could not be read</h3>
        <p className="text-sm text-amber-800">Nothing has been charged. Please try again.</p>
        <Button variant="outline" onClick={onRefresh}>
          <RefreshCw className="h-4 w-4 mr-2" /> Try again
        </Button>
      </div>
    );
  }

  if (decision.view === 'choose') {
    return (
      <div className="space-y-3">
        <p className="text-sm font-medium">Choose how you want to pay</p>
        <div className="grid gap-3 sm:grid-cols-2">
          <div className="rounded-lg border p-4 space-y-3">
            <div className="flex items-center gap-2">
              <CreditCard className="h-5 w-5 text-primary" />
              <span className="font-semibold text-sm">Pay Online</span>
            </div>
            <p className="text-xs text-muted-foreground">
              {decision.onlineOffered && onPayOnline
                ? 'Pay now by card or online account.'
                : 'Online payment is not available at the moment. Please use Pay Offline.'}
            </p>
            <Button
              className="w-full"
              disabled={!decision.onlineOffered || !onPayOnline || opening}
              onClick={() => onPayOnline?.()}
            >
              <CreditCard className="h-4 w-4 mr-2" />
              {decision.onlineOffered && onPayOnline ? 'Pay Online' : 'Online payment unavailable'}
            </Button>
          </div>
          <div className="rounded-lg border p-4 space-y-3">
            <div className="flex items-center gap-2">
              <Banknote className="h-5 w-5 text-primary" />
              <span className="font-semibold text-sm">Pay Offline</span>
            </div>
            <p className="text-xs text-muted-foreground">
              Bank transfer, wire transfer, cheque, manager's cheque, demand draft or cash. Proof of
              payment is required.
            </p>
            <Button
              variant="outline"
              className="w-full"
              disabled={!decision.offlineOffered || opening}
              onClick={() => void openOffline(null)}
            >
              {opening
                ? <Loader2 className="h-4 w-4 mr-2 animate-spin" />
                : <Banknote className="h-4 w-4 mr-2" />}
              Pay Offline
            </Button>
          </div>
        </div>
        <p className="text-xs text-muted-foreground text-center">
          Payment is mandatory before final submission.
        </p>
      </div>
    );
  }

  if (decision.view === 'proof_required') {
    return (
      <div className="rounded-lg border border-amber-200 bg-amber-50/50 p-6 text-center space-y-3">
        <Paperclip className="h-8 w-8 text-amber-600 mx-auto" />
        <h3 className="font-semibold text-amber-900">Attach proof to finish</h3>
        <p className="text-sm text-amber-800">
          Your offline payment details{amountText ? ` (${amountText})` : ''} are saved. Attach proof of
          payment and submit the declaration before you can submit the application.
        </p>
        <Button disabled={opening || !attempt} onClick={() => void openOffline(attempt?.id || null)}>
          <Paperclip className="h-4 w-4 mr-2" /> Attach proof of payment
        </Button>
      </div>
    );
  }

  if (decision.view === 'awaiting_finance') {
    return (
      <div className="rounded-lg border border-emerald-200 bg-emerald-50/50 p-6 text-center space-y-2">
        <Clock className="h-8 w-8 text-emerald-600 mx-auto" />
        <h3 className="font-semibold text-emerald-800">Payment declared - awaiting Finance verification</h3>
        <p className="text-sm text-emerald-700">
          {methodLabel(attempt?.offline_method)}{amountText ? ` of ${amountText}` : ''}
          {attempt?.reference ? `, reference ${attempt.reference}` : ''}.
        </p>
        <p className="text-sm text-emerald-700">
          {decision.canSubmit
            ? 'You can now submit your application. Finance will verify the payment.'
            : 'This declaration does not yet cover the full amount payable, so the application cannot be submitted.'}
        </p>
      </div>
    );
  }

  if (decision.view === 'paid') {
    return (
      <div className="rounded-lg border border-emerald-200 bg-emerald-50/50 p-6 text-center space-y-2">
        <CheckCircle2 className="h-10 w-10 text-emerald-600 mx-auto" />
        <h3 className="font-semibold text-emerald-800">Payment Completed</h3>
        <p className="text-sm text-emerald-700">
          {decision.canSubmit
            ? 'A payment has been received for this application.'
            : 'A payment is recorded for this application, but it cannot be accepted for submission. Please contact the regulator.'}
        </p>
      </div>
    );
  }

  if (decision.view === 'not_required') return null;

  return (
    <div className="rounded-lg border border-amber-200 bg-amber-50/50 p-6 text-center space-y-2">
      <AlertCircle className="h-8 w-8 text-amber-600 mx-auto" />
      <h3 className="font-semibold text-amber-900">
        {decision.view === 'under_reconciliation' ? 'Payment under review by Finance' : 'Online payment in progress'}
      </h3>
      <p className="text-sm text-amber-800">
        {decision.view === 'under_reconciliation'
          ? 'A payment for this application is being reconciled by Finance. No further payment can be made until that is resolved.'
          : 'An online payment is in progress for this application. Wait for it to finish before paying another way.'}
      </p>
      <Button variant="outline" onClick={onRefresh}>
        <RefreshCw className="h-4 w-4 mr-2" /> Check again
      </Button>
    </div>
  );
  })();

  // The window lives at one fixed place, outside the status views, so a change
  // of status while it is open can never rebuild it and blank what was entered.
  return (
    <>
      {body}
      <OfflinePaymentDialog
        open={offlineOpen}
        onOpenChange={(next) => { setOfflineOpen(next); if (!next) onRefresh(); }}
        applicationId={applicationId}
        resumePaymentId={resumeId}
        onDeclared={onDeclared}
      />
    </>
  );
}
