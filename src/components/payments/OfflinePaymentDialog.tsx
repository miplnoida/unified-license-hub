import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { reportUploadError, uploadAccept, uploadFileError } from '@/lib/uploadRules';
import { useEffect, useRef, useState } from 'react';
import {
  Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle,
} from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { toast } from 'sonner';
import { AlertCircle, Banknote, FileText, Loader2, X } from 'lucide-react';
import {
  fetchFeeAssessmentState, feeErrorMessage, money, num,
} from '@/lib/fees/assessmentClient';
import {
  DUPLICATE_REFERENCE_MESSAGE, normaliseOfflineReference, offlineReferenceError, offlineReferenceHint,
} from '@/lib/offlinePaymentReference';

export const OFFLINE_METHODS = [
  { value: 'bank_transfer', label: 'Bank transfer' },
  { value: 'wire_transfer', label: 'Wire transfer' },
  { value: 'cheque', label: 'Cheque' },
  { value: 'manager_cheque', label: "Manager's cheque" },
  { value: 'demand_draft', label: 'Demand draft' },
  { value: 'cash', label: 'Cash / over-the-counter' },
] as const;

const MAX_PROOF_SIZE = 10 * 1024 * 1024;
const PROOF_TYPES = [
  'application/pdf', 'image/jpeg', 'image/png', 'image/webp',
  'application/msword', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
];

interface Props {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  applicationId: string;
  /** The payment record changed (saved, withdrawn or declared). */
  onSubmitted?: () => void;
  /** The declaration was accepted and sent to Finance; the window has closed. */
  onDeclared?: () => void;
  /** Saved offline details still waiting for proof: ask only for the proof. */
  resumePaymentId?: string | null;
}

/**
 * Applicant-facing declaration of an offline payment (bank transfer, cheque,
 * cash…), made in ONE submission: the details are saved, the proof is uploaded
 * and the declaration is sent to Finance by a single button. The amount is the
 * server's outstanding balance; the server refuses a different amount, a
 * mismatched currency, a duplicate reference, or a second declaration.
 *
 * Once details are saved they are never asked for again: a failed proof upload
 * leaves the window on "attach proof" for that saved payment.
 */
export function OfflinePaymentDialog({
  open, onOpenChange, applicationId, onSubmitted, onDeclared, resumePaymentId,
}: Props) {
  const { user } = useAuth();
  const [method, setMethod] = useState<string>('bank_transfer');
  const [paymentDate, setPaymentDate] = useState<string>(new Date().toISOString().slice(0, 10));
  const [reference, setReference] = useState('');
  // The message appears once the applicant has typed, pasted or left the field.
  const [referenceTouched, setReferenceTouched] = useState(false);
  // A reference the server refused as already used stays refused until it is changed.
  const [duplicateReference, setDuplicateReference] = useState<string | null>(null);
  const [bankName, setBankName] = useState('');
  const [remarks, setRemarks] = useState('');
  const [files, setFiles] = useState<File[]>([]);
  const [savedPaymentId, setSavedPaymentId] = useState<string | null>(null);
  const [savedProofs, setSavedProofs] = useState(0);
  const [outstanding, setOutstanding] = useState<number | null>(null);
  const [currency, setCurrency] = useState<string>('');
  const [loading, setLoading] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // A second click while a submission is running must never start another one.
  const running = useRef(false);

  const reset = () => {
    setSavedPaymentId(null);
    setSavedProofs(0);
    setReference('');
    setReferenceTouched(false);
    setDuplicateReference(null);
    setBankName('');
    setRemarks('');
    setFiles([]);
    setOutstanding(null);
    setError(null);
  };

  useEffect(() => {
    if (!open) return;
    let active = true;
    setError(null);
    setLoading(true);
    fetchFeeAssessmentState(applicationId)
      .then((state) => {
        if (!active) return;
        setOutstanding(num(state?.outstanding));
        setCurrency(state?.currency || '');
      })
      .catch((e) => {
        if (!active) return;
        setOutstanding(null);
        setError(feeErrorMessage(e));
      })
      .finally(() => { if (active) setLoading(false); });
    return () => { active = false; };
  }, [open, applicationId]);

  // Resuming saved details: count the proof already attached to that payment.
  useEffect(() => {
    if (!open || !resumePaymentId) return;
    let active = true;
    setSavedPaymentId(resumePaymentId);
    (supabase as any)
      .from('payment_attachments')
      .select('id')
      .eq('payment_id', resumePaymentId)
      .then(({ data }: { data: unknown[] | null }) => { if (active) setSavedProofs((data || []).length); });
    return () => { active = false; };
  }, [open, resumePaymentId]);

  const close = () => {
    if (running.current) return;
    onOpenChange(false);
    reset();
  };

  const addFiles = async (list: File[]) => {
    if (!list.length) return;
    const next = [...files];
    const problems: string[] = [];
    let formatProblem: string | null = null;
    for (const file of list) {
      if (file.size > MAX_PROOF_SIZE) { problems.push(`${file.name} is larger than 10 MB.`); continue; }
      const formatError = await uploadFileError(file, 'any');
      if (formatError) formatProblem = formatError;
      else if (next.some((f) => f.name === file.name)) problems.push(`${file.name} is already attached.`);
      else next.push(file);
    }
    reportUploadError('offline-payment-proof', formatProblem);
    setFiles(next);
    setError(problems.length ? problems.join(' ') : null);
  };

  const detailsSaved = !!savedPaymentId;
  const needsBank = method !== 'cash';
  // Judged again on every entry, paste and change of payment method.
  const referenceIsDuplicate = !!duplicateReference
    && normaliseOfflineReference(reference) === duplicateReference;
  const referenceError = offlineReferenceError(method, reference)
    ?? (referenceIsDuplicate ? DUPLICATE_REFERENCE_MESSAGE : null);
  const showReferenceError = !!referenceError && (referenceTouched || reference.length > 0);
  const detailsReady = detailsSaved || (
    outstanding !== null && outstanding > 0 && !!paymentDate
    && !referenceError
    && (!needsBank || bankName.trim().length >= 2)
  );
  const proofReady = files.length > 0 || savedProofs > 0;
  const canSubmit = !busy && !loading && detailsReady && proofReady && !!user;

  const submit = async () => {
    if (running.current || !canSubmit || !user) return;
    running.current = true;
    setBusy(true);
    setError(null);
    try {
      // 1. Save the details - once. A saved payment is never created again.
      let paymentId = savedPaymentId;
      if (!paymentId) {
        const { data, error: rpcError } = await supabase.rpc('submit_offline_payment', {
          _application_id: applicationId,
          _amount: outstanding as number,
          _offline_method: method,
          _payment_date: paymentDate,
          _reference: reference.trim(),
          _bank_name: bankName.trim() || null,
          _remarks: remarks.trim() || null,
        });
        if (rpcError && /DUPLICATE_PAYMENT_REFERENCE/i.test(rpcError.message || '')) {
          // Shown under the field; nothing was saved, so the entries stay for correction.
          setDuplicateReference(normaliseOfflineReference(reference));
          setReferenceTouched(true);
          return;
        }
        if (rpcError) throw new Error(rpcError.message || 'The payment could not be recorded.');
        const result = data as { ok?: boolean; message?: string; payment_id?: string; resumed?: boolean } | null;
        if (!result?.ok || !result.payment_id) throw new Error(result?.message || 'Could not record the payment.');
        paymentId = result.payment_id;
        setSavedPaymentId(paymentId);
        if (result.resumed) {
          // Details were already saved earlier; the server kept those, not these entries.
          throw new Error(
            'Offline payment details were already saved for this application, so the details just entered were not used. '
            + 'Press "Submit payment" to send the saved payment with this proof, or withdraw it to start again.',
          );
        }
      }

      // 2. Upload the proof chosen in this form.
      let remaining = files;
      for (const file of files) {
        const filePath = `${user.id}/${paymentId}/${Date.now()}_${file.name}`;
        const { error: uploadError } = await supabase.storage
          .from('payment-documents')
          .upload(filePath, file, { contentType: file.type });
        if (uploadError) {
          throw new Error(`Your payment details are saved, but ${file.name} could not be uploaded: ${uploadError.message}`);
        }
        const { error: insertError } = await (supabase as any).from('payment_attachments').insert({
          payment_id: paymentId,
          file_name: file.name,
          file_path: filePath,
          file_size: file.size,
          mime_type: file.type,
          bucket_name: 'payment-documents',
          uploaded_by: user.id,
        });
        if (insertError) {
          throw new Error(`Your payment details are saved, but ${file.name} could not be recorded: ${insertError.message}`);
        }
        remaining = remaining.filter((f) => f !== file);
        setFiles(remaining);
        setSavedProofs((n) => n + 1);
      }

      // 3. Send the declaration to Finance.
      const { data: declared, error: declareError } = await (supabase as any)
        .rpc('offline_payment_declare', { _payment_id: paymentId });
      if (declareError) throw new Error(declareError.message || 'Could not submit the declaration.');
      if (!declared?.ok) throw new Error(declared?.message || 'Could not submit the declaration.');

      running.current = false;
      toast.success('Offline payment submitted. Finance will verify the payment.');
      onOpenChange(false);
      reset();
      onSubmitted?.();
      onDeclared?.();
    } catch (e) {
      setError(feeErrorMessage(e));
    } finally {
      running.current = false;
      setBusy(false);
    }
  };

  const withdraw = async () => {
    if (running.current || !savedPaymentId) return;
    running.current = true;
    setBusy(true);
    setError(null);
    try {
      const { data, error: rpcError } = await (supabase as any)
        .rpc('offline_payment_withdraw', { _payment_id: savedPaymentId });
      if (rpcError) throw new Error(rpcError.message || 'The payment could not be recorded.');
      if (!data?.ok) throw new Error(data?.message || 'The saved payment could not be withdrawn.');
      running.current = false;
      toast.success('Saved payment details withdrawn. You can enter the payment again.');
      onOpenChange(false);
      reset();
      onSubmitted?.();
    } catch (e) {
      setError(feeErrorMessage(e));
    } finally {
      running.current = false;
      setBusy(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={(next) => (next ? onOpenChange(true) : close())}>
      <DialogContent className="sm:max-w-lg max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2">
            <Banknote className="h-5 w-5 text-primary" /> Record offline payment
          </DialogTitle>
          <DialogDescription>
            Declare a payment made outside the portal and attach proof of payment. Finance will
            verify it.
          </DialogDescription>
        </DialogHeader>

        <div className="space-y-4">
          <div className="rounded-lg border bg-muted/30 p-3 text-sm">
            {loading ? (
              <span className="flex items-center gap-2 text-muted-foreground">
                <Loader2 className="h-3.5 w-3.5 animate-spin" /> Reading outstanding balance…
              </span>
            ) : outstanding === null ? (
              <span className="text-destructive">
                The outstanding balance could not be read. Recording a payment is unavailable.
              </span>
            ) : (
              <span className="flex justify-between">
                <span className="text-muted-foreground">Amount payable</span>
                <span className="font-mono font-semibold">{money(outstanding, currency)}</span>
              </span>
            )}
          </div>

          {detailsSaved ? (
            <div className="rounded-lg border border-amber-200 bg-amber-50 p-4 text-sm dark:border-amber-900/40 dark:bg-amber-950/30">
              <p className="font-semibold text-amber-900 dark:text-amber-200">Payment details are saved</p>
              <p className="mt-1 text-amber-800 dark:text-amber-300">
                Attach proof of payment and press "Submit payment". The details are not needed again.
              </p>
            </div>
          ) : (
            <>
              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-2">
                  <Label>Payment method</Label>
                  <Select value={method} onValueChange={setMethod} disabled={busy}>
                    <SelectTrigger><SelectValue /></SelectTrigger>
                    <SelectContent>
                      {OFFLINE_METHODS.map((m) => (
                        <SelectItem key={m.value} value={m.value}>{m.label}</SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </div>
                <div className="space-y-2">
                  <Label htmlFor="offline-date">Payment date</Label>
                  <Input
                    id="offline-date"
                    type="date"
                    max={new Date().toISOString().slice(0, 10)}
                    value={paymentDate}
                    disabled={busy}
                    onChange={(e) => setPaymentDate(e.target.value)}
                  />
                </div>
                <div className="space-y-2">
                  <Label htmlFor="offline-bank">
                    Bank / institution {needsBank && <span className="text-destructive">*</span>}
                  </Label>
                  <Input
                    id="offline-bank"
                    value={bankName}
                    disabled={busy}
                    onChange={(e) => setBankName(e.target.value)}
                  />
                </div>
                <div className="space-y-2">
                  <Label htmlFor="offline-reference">
                    Reference / cheque number <span className="text-destructive">*</span>
                  </Label>
                  <Input
                    id="offline-reference"
                    value={reference}
                    disabled={busy}
                    onChange={(e) => { setReference(e.target.value); setReferenceTouched(true); }}
                    onBlur={() => setReferenceTouched(true)}
                    aria-invalid={showReferenceError}
                    aria-describedby="offline-reference-note"
                    className={`font-mono ${showReferenceError ? 'border-destructive focus-visible:ring-destructive' : ''}`}
                  />
                  {showReferenceError ? (
                    <p id="offline-reference-note" role="alert" className="text-xs text-destructive">
                      {referenceError}
                    </p>
                  ) : (
                    <p id="offline-reference-note" className="text-xs text-muted-foreground">
                      {offlineReferenceHint(method)}
                    </p>
                  )}
                </div>
              </div>
              <p className="text-xs text-muted-foreground">
                The payment must be for the full amount payable shown above.
              </p>
              <div className="space-y-2">
                <Label htmlFor="offline-remarks">Remarks</Label>
                <Textarea
                  id="offline-remarks"
                  rows={2}
                  value={remarks}
                  disabled={busy}
                  onChange={(e) => setRemarks(e.target.value)}
                />
              </div>
            </>
          )}

          <div className="space-y-2">
            <Label htmlFor="offline-proof">
              Proof of payment <span className="text-destructive">*</span>
            </Label>
            <Input
              id="offline-proof"
              type="file"
              multiple
              accept={uploadAccept('any')}
              disabled={busy}
              onChange={(e) => { const chosen = Array.from(e.target.files ?? []); e.target.value = ''; void addFiles(chosen); }}
            />
            <p className="text-xs text-muted-foreground">
              Deposit slip, cheque image or transfer confirmation, up to 10 MB each.
            </p>
            <UploadRuleNote field="offline-payment-proof" />
            {savedProofs > 0 && (
              <p className="text-xs text-muted-foreground">{savedProofs} proof file(s) already attached.</p>
            )}
            {files.length > 0 && (
              <ul className="space-y-1">
                {files.map((file) => (
                  <li key={file.name} className="flex items-center gap-2 rounded-md border p-2 text-sm">
                    <FileText className="h-4 w-4 shrink-0 text-muted-foreground" />
                    <span className="flex-1 truncate">{file.name}</span>
                    <Button
                      type="button"
                      variant="ghost"
                      size="icon"
                      className="h-6 w-6"
                      disabled={busy}
                      aria-label={`Remove ${file.name}`}
                      onClick={() => setFiles((list) => list.filter((f) => f !== file))}
                    >
                      <X className="h-3.5 w-3.5" />
                    </Button>
                  </li>
                ))}
              </ul>
            )}
          </div>

          {error && (
            <div role="alert" className="flex items-start gap-2 rounded-lg border border-destructive/40 bg-destructive/5 p-3 text-sm text-destructive">
              <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{error}</span>
            </div>
          )}
        </div>

        <DialogFooter>
          {detailsSaved && (
            <Button variant="ghost" onClick={withdraw} disabled={busy} className="sm:mr-auto">
              Withdraw and start again
            </Button>
          )}
          <Button variant="outline" onClick={close} disabled={busy}>Cancel</Button>
          <Button data-rbac="fee_management.edit" onClick={submit} disabled={!canSubmit}>
            {busy && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}
            Submit payment
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
