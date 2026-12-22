import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { Link } from 'react-router-dom';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { AlertTriangle, Loader2, RefreshCw } from 'lucide-react';
import { useRegulator } from '@/contexts/RegulatorContext';
import { feeErrorMessage, money } from '@/lib/fees/assessmentClient';
import { AGE_BUCKETS, ageBucketLabel, asOfDateError, fetchFeeArrearsReport } from '@/lib/fees/arrears';
import { formatDateOnly } from '@/lib/datetime';

const ALL = 'all';
const REQUEST_LABELS: Record<string, string> = { INITIAL: 'New application', POST_LICENSE: 'Post-licence request' };

/**
 * Read-only unpaid fees by age, balances per payer and collections per
 * currency. Everything shown is worked out by the server for the caller's own
 * regulators (`fee_arrears_report`); nothing is summed or converted here, and
 * amounts in different currencies are never added together.
 */
export function FeeArrearsPanel() {
  // Only the regulators this officer's fee rights cover are offered; the server still decides.
  const { managedRegulatorsFor } = useRegulator();
  const regulators = managedRegulatorsFor('fee_management');
  const today = new Date().toISOString().slice(0, 10);
  const [regulator, setRegulator] = useState<string>(ALL);
  const [dateInput, setDateInput] = useState('');
  const [asOf, setAsOf] = useState<string | null>(null);
  const dateError = asOfDateError(dateInput, today);

  const report = useQuery({
    queryKey: ['fee_arrears_report', regulator, asOf],
    queryFn: () => fetchFeeArrearsReport(regulator === ALL ? null : regulator, asOf),
    retry: false,
  });

  const apply = () => {
    if (dateError) return;
    setAsOf(dateInput.trim() || null);
  };

  const r = report.data;

  return (
    <div className="space-y-6">
      <Card>
        <CardContent className="pt-6">
          <div className="grid gap-3 sm:grid-cols-[1fr_1fr_auto] items-end">
            <div className="space-y-1">
              <Label htmlFor="arrears-regulator" className="text-xs">Regulator</Label>
              <Select value={regulator} onValueChange={setRegulator}>
                <SelectTrigger id="arrears-regulator"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={ALL}>All my regulators</SelectItem>
                  {regulators.map(x => <SelectItem key={x.id} value={x.id}>{x.name}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-1">
              <Label htmlFor="arrears-as-of" className="text-xs">Position as at (blank = today)</Label>
              <Input id="arrears-as-of" placeholder="yyyy-mm-dd" maxLength={10} value={dateInput}
                aria-invalid={!!dateError} aria-describedby={dateError ? 'arrears-as-of-error' : undefined}
                onChange={e => setDateInput(e.target.value)}
                onKeyDown={e => { if (e.key === 'Enter') apply(); }} />
              {dateError && <p id="arrears-as-of-error" className="text-xs text-destructive">{dateError}</p>}
            </div>
            <Button variant="outline" disabled={!!dateError || report.isFetching} onClick={() => { apply(); void report.refetch(); }}>
              {report.isFetching ? <Loader2 className="h-4 w-4 mr-2 animate-spin" /> : <RefreshCw className="h-4 w-4 mr-2" />}
              Show
            </Button>
          </div>
        </CardContent>
      </Card>

      {report.isLoading && (
        <Card><CardContent className="py-10 flex justify-center"><Loader2 className="h-5 w-5 animate-spin text-muted-foreground" /></CardContent></Card>
      )}

      {report.isError && (
        <Card>
          <CardHeader><CardTitle className="text-base">Unpaid fees unavailable</CardTitle></CardHeader>
          <CardContent className="text-sm text-muted-foreground">{feeErrorMessage(report.error)}</CardContent>
        </Card>
      )}

      {r && !report.isError && (
        <>
          <Card>
            <CardHeader className="pb-3">
              <CardTitle className="text-base">Unpaid fees by age — as at {formatDateOnly(r.as_of)}</CardTitle>
              <CardDescription>
                Age is counted from the date a fee fell due. Application fees fall due when they are assessed; renewal and
                other licence fees fall due after their payment period. Each currency is totalled on its own.
              </CardDescription>
            </CardHeader>
            <CardContent>
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Currency</TableHead>
                    <TableHead className="text-right">Fees</TableHead>
                    {AGE_BUCKETS.map(b => <TableHead key={b.key} className="text-right">{b.label}</TableHead>)}
                    <TableHead className="text-right">Total unpaid</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {r.totals_by_currency.length === 0 && (
                    <TableRow><TableCell colSpan={8} className="text-sm text-muted-foreground">No unpaid fees.</TableCell></TableRow>
                  )}
                  {r.totals_by_currency.map(t => (
                    <TableRow key={t.currency}>
                      <TableCell className="font-mono text-xs">{t.currency}</TableCell>
                      <TableCell className="text-right text-xs">{t.assessments}</TableCell>
                      {AGE_BUCKETS.map(b => (
                        <TableCell key={b.key} className="text-right font-mono text-xs">{money(t[b.field], t.currency)}</TableCell>
                      ))}
                      <TableCell className="text-right font-mono text-xs font-semibold">{money(t.outstanding, t.currency)}</TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
              {r.excluded_closed > 0 && (
                <p className="mt-3 text-xs text-muted-foreground">
                  {r.excluded_closed} unpaid fee{r.excluded_closed === 1 ? '' : 's'} on cancelled, withdrawn or rejected applications {r.excluded_closed === 1 ? 'is' : 'are'} not counted.
                </p>
              )}
            </CardContent>
          </Card>

          <Card>
            <CardHeader className="pb-3">
              <CardTitle className="text-base">Balance by payer</CardTitle>
              <CardDescription>What each applicant or institution still owes, per currency.</CardDescription>
            </CardHeader>
            <CardContent>
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Applicant / institution</TableHead>
                    <TableHead>Regulator</TableHead>
                    <TableHead className="text-right">Fees</TableHead>
                    <TableHead className="text-right">Oldest overdue (days)</TableHead>
                    <TableHead className="text-right">Unpaid</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {r.balances_by_party.length === 0 && (
                    <TableRow><TableCell colSpan={5} className="text-sm text-muted-foreground">No balances outstanding.</TableCell></TableRow>
                  )}
                  {r.balances_by_party.map((b, i) => (
                    <TableRow key={`${b.party_name}-${b.currency}-${i}`}>
                      <TableCell className="text-xs">{b.party_name}</TableCell>
                      <TableCell className="text-xs">{b.regulator_name || '—'}</TableCell>
                      <TableCell className="text-right text-xs">{b.assessments}</TableCell>
                      <TableCell className="text-right text-xs">{Math.max(0, Number(b.oldest_days_overdue) || 0)}</TableCell>
                      <TableCell className="text-right font-mono text-xs">{money(b.outstanding, b.currency)}</TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </CardContent>
          </Card>

          <Card>
            <CardHeader className="pb-3">
              <CardTitle className="text-base">Unpaid fees ({r.row_count})</CardTitle>
              <CardDescription>
                Oldest first.{r.row_count > r.rows.length ? ` Showing the first ${r.rows.length}.` : ''}
              </CardDescription>
            </CardHeader>
            <CardContent>
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Fee</TableHead>
                    <TableHead>Application</TableHead>
                    <TableHead>Applicant / institution</TableHead>
                    <TableHead>Type</TableHead>
                    <TableHead>Due</TableHead>
                    <TableHead>Age</TableHead>
                    <TableHead className="text-right">Assessed</TableHead>
                    <TableHead className="text-right">Unpaid</TableHead>
                    <TableHead className="text-right">Awaiting Finance</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {r.rows.length === 0 && (
                    <TableRow><TableCell colSpan={9} className="text-sm text-muted-foreground">No unpaid fees.</TableCell></TableRow>
                  )}
                  {r.rows.map(row => (
                    <TableRow key={row.assessment_id}>
                      <TableCell className="font-mono text-xs">{row.assessment_number}</TableCell>
                      <TableCell className="font-mono text-xs">
                        <Link to={`/applications/${row.application_id}`} className="text-primary hover:underline">
                          {row.application_number || 'Open'}
                        </Link>
                      </TableCell>
                      <TableCell className="text-xs">{row.party_name}</TableCell>
                      <TableCell className="text-xs">{REQUEST_LABELS[row.request_kind || ''] || row.request_kind || '—'}</TableCell>
                      <TableCell className="text-xs">{formatDateOnly(row.due_date)}</TableCell>
                      <TableCell>
                        <Badge variant="outline" className="text-xs">
                          {ageBucketLabel(row.bucket)}{row.days_overdue > 0 ? ` (${row.days_overdue})` : ''}
                        </Badge>
                      </TableCell>
                      <TableCell className="text-right font-mono text-xs">{money(row.assessed_total, row.currency)}</TableCell>
                      <TableCell className="text-right font-mono text-xs">{money(row.outstanding, row.currency)}</TableCell>
                      <TableCell className="text-right font-mono text-xs">
                        {Number(row.awaiting_finance) > 0 ? money(row.awaiting_finance, row.currency) : '—'}
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </CardContent>
          </Card>

          <Card>
            <CardHeader className="pb-3">
              <CardTitle className="text-base">Collections by currency</CardTitle>
              <CardDescription>
                Money confirmed by Finance and applied to fees, with its value in the regulator's base and reporting
                currency at the exchange rate recorded when it was applied. Base and reporting values are shown before refunds.
              </CardDescription>
            </CardHeader>
            <CardContent>
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Regulator</TableHead>
                    <TableHead>Currency</TableHead>
                    <TableHead className="text-right">Payments applied</TableHead>
                    <TableHead className="text-right">Collected</TableHead>
                    <TableHead className="text-right">Refunded</TableHead>
                    <TableHead className="text-right">Net kept</TableHead>
                    <TableHead className="text-right">In base currency</TableHead>
                    <TableHead className="text-right">In reporting currency</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {r.collections.length === 0 && (
                    <TableRow><TableCell colSpan={8} className="text-sm text-muted-foreground">No collections recorded.</TableCell></TableRow>
                  )}
                  {r.collections.map((c, i) => (
                    <TableRow key={`${c.regulator_name}-${c.currency}-${i}`}>
                      <TableCell className="text-xs">{c.regulator_name}</TableCell>
                      <TableCell className="font-mono text-xs">{c.currency}</TableCell>
                      <TableCell className="text-right text-xs">{c.allocations}</TableCell>
                      <TableCell className="text-right font-mono text-xs">{money(c.collected, c.currency)}</TableCell>
                      <TableCell className="text-right font-mono text-xs">{money(c.refunded ?? 0, c.currency)}</TableCell>
                      <TableCell className="text-right font-mono text-xs">{money(c.net_collected ?? c.collected, c.currency)}</TableCell>
                      <TableCell className="text-right font-mono text-xs">{c.base_currency ? money(c.base_amount, c.base_currency) : '—'}</TableCell>
                      <TableCell className="text-right font-mono text-xs">
                        {c.reporting_currency ? money(c.reporting_amount, c.reporting_currency) : '—'}
                        {Number(c.unconverted_allocations) > 0 && (
                          <span className="ml-2 inline-flex items-center gap-1 text-warning">
                            <AlertTriangle className="h-3 w-3" />
                            {c.unconverted_allocations} not converted
                          </span>
                        )}
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
              {r.collections.some(c => Number(c.unconverted_allocations) > 0) && (
                <p className="mt-3 text-xs text-muted-foreground">
                  Payments marked “not converted” had no approved exchange rate when they were applied, so they are left
                  out of the base and reporting totals instead of being estimated.
                </p>
              )}
            </CardContent>
          </Card>
        </>
      )}
    </div>
  );
}
