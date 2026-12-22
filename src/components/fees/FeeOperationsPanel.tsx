import { useCallback, useEffect, useState } from 'react';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';
import { Link } from 'react-router-dom';
import { Loader2, Plus, RefreshCw, Trash2 } from 'lucide-react';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import {
  STATEMENT_SOURCES, emptyStatementLine, financeStatusLabel, reconciliationExceptionLabel,
  statementLineError, statementLinesPayload, type StatementLine,
} from '@/lib/fees/arrears';
import {
  decideFeeRefund,
  decideFeeWaiver,
  executeFeeRefund,
  feeErrorMessage,
  ingestReconciliation,
  money,
  resolveReconciliationItem,
} from '@/lib/fees/assessmentClient';

type Row = Record<string, any>;

/**
 * Regulator financial operations queue on /admin/fees.
 *
 * Reads are scoped by RLS; every mutation goes through the governed F6 RPC
 * adapter (maker-checker waiver / refund decisions, refund execution,
 * reconciliation ingest and exception resolution). No amount is computed here.
 */
export function FeeOperationsPanel() {
  const [waivers, setWaivers] = useState<Row[]>([]);
  const [refunds, setRefunds] = useState<Row[]>([]);
  const [items, setItems] = useState<Row[]>([]);
  const [runs, setRuns] = useState<Row[]>([]);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  // A waiver or refund decision is recorded with the reason the deciding officer types.
  const [decision, setDecision] = useState<{ kind: 'waiver' | 'refund'; id: string; approve: boolean } | null>(null);
  const [decisionReason, setDecisionReason] = useState('');
  const openDecision = (kind: 'waiver' | 'refund', id: string, approve: boolean) => {
    setDecisionReason('');
    setDecision({ kind, id, approve });
  };

  const [source, setSource] = useState('BANK_STATEMENT');
  const [statementRef, setStatementRef] = useState('');
  // Statement lines are typed one per row; the currency list comes from Currency settings.
  const [lines, setLines] = useState<StatementLine[]>([emptyStatementLine()]);
  const [linesTouched, setLinesTouched] = useState(false);
  const [currencies, setCurrencies] = useState<string[]>([]);
  const [recentItems, setRecentItems] = useState<Row[]>([]);
  // Resolving a line and paying out a refund each record what the officer types.
  const [resolving, setResolving] = useState<Row | null>(null);
  const [resolution, setResolution] = useState('');
  const [payout, setPayout] = useState<Row | null>(null);
  const [payoutRef, setPayoutRef] = useState('');
  const today = new Date().toISOString().slice(0, 10);
  const setLine = (i: number, patch: Partial<StatementLine>) =>
    setLines(prev => prev.map((l, n) => (n === i ? { ...l, ...patch } : l)));

  const load = useCallback(async () => {
    setLoading(true);
    const [w, r, i, ru, all] = await Promise.all([
      supabase.from('fee_waivers' as any).select('*').order('requested_at', { ascending: false }).limit(50),
      supabase.from('refunds' as any).select('*').order('created_at', { ascending: false }).limit(50),
      supabase.from('fee_reconciliation_items' as any).select('*').in('status', ['UNMATCHED', 'EXCEPTION']).order('created_at', { ascending: false }).limit(50),
      supabase.from('fee_reconciliation_runs' as any).select('*').order('created_at', { ascending: false }).limit(10),
      supabase.from('fee_reconciliation_items' as any).select('*').order('created_at', { ascending: false }).limit(50),
    ]);
    setRecentItems((all.data as Row[]) || []);
    setWaivers((w.data as Row[]) || []);
    setRefunds((r.data as Row[]) || []);
    setItems((i.data as Row[]) || []);
    setRuns((ru.data as Row[]) || []);
    setLoading(false);
  }, []);

  useEffect(() => { void load(); }, [load]);

  // Currencies offered on a statement line are the active ones in Currency settings.
  useEffect(() => {
    let cancelled = false;
    void (async () => {
      const { data } = await (supabase as any).from('currencies').select('code, is_active').order('code');
      if (cancelled) return;
      setCurrencies(((data as Row[]) || []).filter(c => c.is_active).map(c => String(c.code)));
    })();
    return () => { cancelled = true; };
  }, []);

  const lineErrors = lines.map(l => statementLineError(l, today));
  const linesReady = lineErrors.every(e => !e);

  const ingest = async () => {
    setLinesTouched(true);
    if (!statementRef.trim() || !linesReady) return;
    setBusy(true);
    try {
      const res = await ingestReconciliation(source, statementRef.trim(), statementLinesPayload(lines) as any);
      toast.success(`Statement loaded: ${res.matched} matched, ${res.unmatched} unmatched, ${res.exceptions} need review.`);
      setStatementRef('');
      setLines([emptyStatementLine()]);
      setLinesTouched(false);
      await load();
    } catch (e) {
      // Nothing was saved; the typed lines stay for correction.
      toast.error(feeErrorMessage(e));
    } finally {
      setBusy(false);
    }
  };

  const confirmResolve = async () => {
    if (!resolving || resolution.trim().length < 10) return;
    setBusy(true);
    try {
      await resolveReconciliationItem(resolving.id, resolution.trim());
      toast.success('Statement line resolved');
      setResolving(null);
      await load();
    } catch (e) {
      toast.error(feeErrorMessage(e));
    } finally {
      setBusy(false);
    }
  };

  const confirmPayout = async () => {
    if (!payout || payoutRef.trim().length < 3) return;
    setBusy(true);
    try {
      await executeFeeRefund(payout.id, payoutRef.trim());
      toast.success('Refund recorded as paid out');
      setPayout(null);
      await load();
    } catch (e) {
      toast.error(feeErrorMessage(e));
    } finally {
      setBusy(false);
    }
  };


  const confirmDecision = async () => {
    if (!decision) return;
    const reason = decisionReason.trim();
    if (reason.length < 10) return;
    setBusy(true);
    try {
      if (decision.kind === 'waiver') await decideFeeWaiver(decision.id, decision.approve, reason);
      else await decideFeeRefund(decision.id, decision.approve ? 'approved' : 'rejected', reason);
      toast.success(`${decision.kind === 'waiver' ? 'Waiver' : 'Refund'} ${decision.approve ? 'approved' : 'rejected'}`);
      setDecision(null);
      await load();
    } catch (e) {
      // Keep the dialog and the typed reason so the officer can correct and retry.
      toast.error(feeErrorMessage(e));
    } finally {
      setBusy(false);
    }
  };

  if (loading) {
    return <Card><CardContent className="py-10 flex justify-center"><Loader2 className="h-5 w-5 animate-spin text-muted-foreground" /></CardContent></Card>;
  }

  return (
    <div className="space-y-6">
      <Dialog open={!!decision} onOpenChange={(o) => { if (!o && !busy) setDecision(null); }}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>
              {decision?.approve ? 'Approve' : 'Reject'} {decision?.kind === 'waiver' ? 'waiver' : 'refund'}
            </DialogTitle>
            <DialogDescription>
              Your reason is recorded with the decision and shown in the audit history.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-1">
            <Label htmlFor="fee-decision-reason">Reason for decision *</Label>
            <Textarea
              id="fee-decision-reason" rows={4} value={decisionReason}
              onChange={e => setDecisionReason(e.target.value)}
              placeholder="At least 10 characters"
            />
            {decisionReason.trim().length > 0 && decisionReason.trim().length < 10 && (
              <p className="text-xs text-destructive">Enter at least 10 characters.</p>
            )}
          </div>
          <DialogFooter>
            <Button variant="outline" disabled={busy} onClick={() => setDecision(null)}>Cancel</Button>
            <Button
              data-rbac="fee_management.edit"
              variant={decision?.approve ? 'default' : 'destructive'}
              disabled={busy || decisionReason.trim().length < 10}
              onClick={() => void confirmDecision()}
            >
              {busy && <Loader2 className="h-4 w-4 mr-2 animate-spin" />}
              Confirm {decision?.approve ? 'approval' : 'rejection'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={!!resolving} onOpenChange={(o) => { if (!o && !busy) setResolving(null); }}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Resolve statement line</DialogTitle>
            <DialogDescription>
              {resolving ? `${resolving.external_reference} — ${reconciliationExceptionLabel(resolving.exception_code)}` : ''}
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-1">
            <Label htmlFor="fee-resolution">How was this resolved? *</Label>
            <Textarea id="fee-resolution" rows={4} value={resolution} onChange={e => setResolution(e.target.value)} placeholder="At least 10 characters" />
            {resolution.trim().length > 0 && resolution.trim().length < 10 && (
              <p className="text-xs text-destructive">Enter at least 10 characters.</p>
            )}
          </div>
          <DialogFooter>
            <Button variant="outline" disabled={busy} onClick={() => setResolving(null)}>Cancel</Button>
            <Button data-rbac="fee_management.edit" disabled={busy || resolution.trim().length < 10} onClick={() => void confirmResolve()}>
              {busy && <Loader2 className="h-4 w-4 mr-2 animate-spin" />}Confirm resolution
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={!!payout} onOpenChange={(o) => { if (!o && !busy) setPayout(null); }}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Record refund payout</DialogTitle>
            <DialogDescription>
              {payout ? `${money(payout.amount, payout.currency)} — enter the bank or payout reference of the money returned.` : ''}
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-1">
            <Label htmlFor="fee-payout-ref">Payout reference *</Label>
            <Input id="fee-payout-ref" value={payoutRef} maxLength={60} onChange={e => setPayoutRef(e.target.value)} />
            {payoutRef.trim().length > 0 && payoutRef.trim().length < 3 && (
              <p className="text-xs text-destructive">Enter at least 3 characters.</p>
            )}
          </div>
          <DialogFooter>
            <Button variant="outline" disabled={busy} onClick={() => setPayout(null)}>Cancel</Button>
            <Button data-rbac="fee_management.edit" disabled={busy || payoutRef.trim().length < 3} onClick={() => void confirmPayout()}>
              {busy && <Loader2 className="h-4 w-4 mr-2 animate-spin" />}Confirm payout
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <div className="flex justify-end">
        <Button variant="outline" size="sm" onClick={() => void load()} disabled={busy}>
          <RefreshCw className="h-3.5 w-3.5 mr-2" /> Refresh
        </Button>
      </div>

      {/* Waivers */}
      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="text-base">Waivers &amp; exemptions</CardTitle>
          <CardDescription>Maker-checker: the requester can never approve their own waiver.</CardDescription>
        </CardHeader>
        <CardContent>
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Kind</TableHead>
                <TableHead className="text-right">Requested</TableHead>
                <TableHead className="text-right">Approved</TableHead>
                <TableHead>Status</TableHead>
                <TableHead>Justification</TableHead>
                <TableHead className="text-right">Decision</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {waivers.length === 0 && (
                <TableRow><TableCell colSpan={6} className="text-sm text-muted-foreground">No waiver requests.</TableCell></TableRow>
              )}
              {waivers.map(w => (
                <TableRow key={w.id}>
                  <TableCell className="text-xs">{w.waiver_kind}</TableCell>
                  <TableCell className="text-right font-mono text-xs">{money(w.requested_amount, w.currency)}</TableCell>
                  <TableCell className="text-right font-mono text-xs">{w.approved_amount == null ? '—' : money(w.approved_amount, w.currency)}</TableCell>
                  <TableCell><Badge variant="outline" className="text-xs">{financeStatusLabel(w.status)}</Badge></TableCell>
                  <TableCell className="text-xs max-w-[240px] truncate">{w.request_reason}</TableCell>
                  <TableCell className="text-right">
                    {w.status === 'PENDING' && (
                      <PermissionGate module="fee_management" action="edit">
                        <div className="flex justify-end gap-1">
                          <Button
                            data-rbac="fee_management.edit" size="sm" variant="outline" disabled={busy}
                            onClick={() => openDecision('waiver', w.id, true)}
                          >Approve</Button>
                          <Button
                            data-rbac="fee_management.edit" size="sm" variant="ghost" disabled={busy}
                            onClick={() => openDecision('waiver', w.id, false)}
                          >Reject</Button>
                        </div>
                      </PermissionGate>
                    )}
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </CardContent>
      </Card>

      {/* Refunds */}
      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="text-base">Refunds</CardTitle>
          <CardDescription>A different officer decides each request; an approved refund is then recorded as paid out with its payout reference.</CardDescription>
        </CardHeader>
        <CardContent>
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Payment</TableHead>
                <TableHead className="text-right">Amount</TableHead>
                <TableHead>Status</TableHead>
                <TableHead>Reference</TableHead>
                <TableHead className="text-right">Action</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {refunds.length === 0 && (
                <TableRow><TableCell colSpan={5} className="text-sm text-muted-foreground">No refund requests.</TableCell></TableRow>
              )}
              {refunds.map(r => (
                <TableRow key={r.id}>
                  <TableCell className="font-mono text-xs">
                    <Link to={`/payments/${r.payment_id}`} className="text-primary hover:underline">
                      {String(r.payment_id).slice(0, 8)}
                    </Link>
                  </TableCell>
                  <TableCell className="text-right font-mono text-xs">{money(r.amount, r.currency)}</TableCell>
                  <TableCell><Badge variant="outline" className="text-xs">{financeStatusLabel(r.status)}</Badge></TableCell>
                  <TableCell className="font-mono text-xs">{r.refund_reference || '—'}</TableCell>
                  <TableCell className="text-right">
                    <PermissionGate module="fee_management" action="edit">
                      <div className="flex justify-end gap-1">
                        {r.status === 'pending' && (
                          <>
                            <Button data-rbac="fee_management.edit" size="sm" variant="outline" disabled={busy}
                              onClick={() => openDecision('refund', r.id, true)}
                            >Approve</Button>
                            <Button data-rbac="fee_management.edit" size="sm" variant="ghost" disabled={busy}
                              onClick={() => openDecision('refund', r.id, false)}
                            >Reject</Button>
                          </>
                        )}
                        {r.status === 'approved' && (
                          <Button data-rbac="fee_management.edit" size="sm" disabled={busy}
                            onClick={() => { setPayoutRef(''); setPayout(r); }}
                          >Record payout</Button>
                        )}
                      </div>
                    </PermissionGate>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </CardContent>
      </Card>

      {/* Reconciliation */}
      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="text-base">Reconciliation</CardTitle>
          <CardDescription>
Load a bank or provider statement. Each line is matched to a recorded payment by its reference; lines that do not match, differ or repeat are listed for review.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          <PermissionGate module="fee_management" action="edit">
            <div className="rounded-lg border p-3 space-y-3">
              <div className="grid gap-2 sm:grid-cols-2">
                <div className="space-y-1">
                  <Label className="text-xs" htmlFor="fee-stmt-source">Statement source *</Label>
                  <Select value={source} onValueChange={setSource}>
                    <SelectTrigger id="fee-stmt-source"><SelectValue /></SelectTrigger>
                    <SelectContent>
                      {STATEMENT_SOURCES.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                    </SelectContent>
                  </Select>
                </div>
                <div className="space-y-1">
                  <Label className="text-xs" htmlFor="fee-stmt-ref">Statement reference *</Label>
                  <Input id="fee-stmt-ref" value={statementRef} maxLength={80} onChange={e => setStatementRef(e.target.value)}
                    aria-invalid={linesTouched && !statementRef.trim()} />
                  {linesTouched && !statementRef.trim() && (
                    <p className="text-xs text-destructive">Enter the statement reference.</p>
                  )}
                </div>
              </div>
              <div className="space-y-2">
                <p className="text-xs font-medium">Statement lines</p>
                {lines.map((l, i) => (
                  <div key={i} className="space-y-1">
                    <div className="grid gap-2 sm:grid-cols-[2fr_1fr_1fr_1fr_auto] items-end">
                      <div className="space-y-1">
                        <Label className="text-xs" htmlFor={`fee-line-ref-${i}`}>Reference *</Label>
                        <Input id={`fee-line-ref-${i}`} value={l.reference} maxLength={80} onChange={e => setLine(i, { reference: e.target.value })} />
                      </div>
                      <div className="space-y-1">
                        <Label className="text-xs" htmlFor={`fee-line-amt-${i}`}>Amount *</Label>
                        <Input id={`fee-line-amt-${i}`} inputMode="decimal" value={l.amount} maxLength={15} onChange={e => setLine(i, { amount: e.target.value })} />
                      </div>
                      <div className="space-y-1">
                        <Label className="text-xs" htmlFor={`fee-line-ccy-${i}`}>Currency *</Label>
                        <Select value={l.currency || 'none'} onValueChange={v => setLine(i, { currency: v === 'none' ? '' : v })}>
                          <SelectTrigger id={`fee-line-ccy-${i}`}><SelectValue /></SelectTrigger>
                          <SelectContent>
                            <SelectItem value="none">Choose…</SelectItem>
                            {currencies.map(c => <SelectItem key={c} value={c}>{c}</SelectItem>)}
                          </SelectContent>
                        </Select>
                      </div>
                      <div className="space-y-1">
                        <Label className="text-xs" htmlFor={`fee-line-date-${i}`}>Value date</Label>
                        <Input id={`fee-line-date-${i}`} placeholder="yyyy-mm-dd" value={l.value_date} maxLength={10} onChange={e => setLine(i, { value_date: e.target.value })} />
                      </div>
                      <Button type="button" variant="ghost" size="icon" aria-label={`Remove line ${i + 1}`} disabled={busy || lines.length === 1}
                        onClick={() => setLines(prev => prev.filter((_, n) => n !== i))}>
                        <Trash2 className="h-4 w-4" />
                      </Button>
                    </div>
                    {linesTouched && lineErrors[i] && (
                      <p className="text-xs text-destructive">Line {i + 1}: {lineErrors[i]}</p>
                    )}
                  </div>
                ))}
                <Button type="button" variant="outline" size="sm" disabled={busy || lines.length >= 500}
                  onClick={() => setLines(prev => [...prev, emptyStatementLine(prev[prev.length - 1]?.currency || '')])}>
                  <Plus className="h-3.5 w-3.5 mr-2" /> Add line
                </Button>
              </div>
              <Button data-rbac="fee_management.edit" size="sm" disabled={busy} onClick={() => void ingest()}>
                {busy && <Loader2 className="h-4 w-4 mr-2 animate-spin" />}Load statement
              </Button>
            </div>
          </PermissionGate>

          {runs.length > 0 && (
            <div className="text-xs text-muted-foreground">
              Latest runs:{' '}
              {runs.map(r => (
                <span key={r.id} className="mr-3 font-mono">
                  {r.statement_reference || r.source}: {r.matched_items} of {r.total_items} matched
                </span>
              ))}
            </div>
          )}

          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>External reference</TableHead>
                <TableHead className="text-right">Amount</TableHead>
                <TableHead>Status</TableHead>
                <TableHead>Exception</TableHead>
                <TableHead className="text-right">Resolve</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {items.length === 0 && (
                <TableRow><TableCell colSpan={5} className="text-sm text-muted-foreground">No open reconciliation items.</TableCell></TableRow>
              )}
              {items.map(i => (
                <TableRow key={i.id}>
                  <TableCell className="font-mono text-xs">{i.external_reference}</TableCell>
                  <TableCell className="text-right font-mono text-xs">{money(i.external_amount, i.external_currency)}</TableCell>
                  <TableCell><Badge variant="outline" className="text-xs">{financeStatusLabel(i.status)}</Badge></TableCell>
                  <TableCell className="text-xs">{reconciliationExceptionLabel(i.exception_code)}</TableCell>
                  <TableCell className="text-right">
                    <PermissionGate module="fee_management" action="edit">
                      <Button data-rbac="fee_management.edit" size="sm" variant="outline" disabled={busy}
                        onClick={() => { setResolution(''); setResolving(i); }}
                      >Resolve</Button>
                    </PermissionGate>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>

          <div className="space-y-2">
            <p className="text-sm font-medium">Recent statement lines</p>
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Reference</TableHead>
                  <TableHead className="text-right">Amount</TableHead>
                  <TableHead>Value date</TableHead>
                  <TableHead>Result</TableHead>
                  <TableHead>Note</TableHead>
                  <TableHead>Payment</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {recentItems.length === 0 && (
                  <TableRow><TableCell colSpan={6} className="text-sm text-muted-foreground">No statement lines yet.</TableCell></TableRow>
                )}
                {recentItems.map(i => (
                  <TableRow key={i.id}>
                    <TableCell className="font-mono text-xs">{i.external_reference}</TableCell>
                    <TableCell className="text-right font-mono text-xs">{money(i.external_amount, i.external_currency)}</TableCell>
                    <TableCell className="text-xs">{i.external_date || '—'}</TableCell>
                    <TableCell><Badge variant="outline" className="text-xs">{financeStatusLabel(i.status)}</Badge></TableCell>
                    <TableCell className="text-xs max-w-[260px]">{i.status === 'RESOLVED' ? i.resolution : reconciliationExceptionLabel(i.exception_code)}</TableCell>
                    <TableCell className="text-xs">
                      {i.payment_id
                        ? <Link to={`/payments/${i.payment_id}`} className="text-primary hover:underline">Open payment</Link>
                        : '—'}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
        </CardContent>
      </Card>
    </div>
  );
}
