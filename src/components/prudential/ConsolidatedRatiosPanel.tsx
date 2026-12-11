import { AlertTriangle } from 'lucide-react';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Badge } from '@/components/ui/badge';
import { formatDateTime } from '@/lib/datetime';
import {
  formatRatioValue, formatAmount, formatRunAmount, isLegacySnapshot, runMemberStatusLabel, runWarningText,
  unavailableDetail, LEGACY_SNAPSHOT_LABEL,
  type ConsolidatedRatio, type ConsolidationRun,
} from '@/lib/groupConsolidation';

interface Props {
  /** The period's snapshot (earlier-method snapshots carry their own ratio lines). */
  snapshot?: { latest_run_id?: string | null; ratios?: ConsolidatedRatio[] } | null;
  /** The run the snapshot points to, when there is one. */
  run?: ConsolidationRun | null;
}

/**
 * PRU-21 — consolidated position for a period. A run shows the summed amounts (gross, eliminated,
 * consolidated) and the ratios recalculated from them. A snapshot with no run behind it was produced
 * by the earlier averaging method and is shown as it was stored, labelled as such.
 */
export function ConsolidatedRatiosPanel({ snapshot, run }: Props) {
  if (!snapshot) {
    return (
      <p className="text-sm text-muted-foreground">
        No consolidated figures for this period. Recompute after member returns are accepted.
      </p>
    );
  }

  if (isLegacySnapshot(snapshot) || !run) {
    const ratios = snapshot.ratios ?? [];
    return (
      <div className="space-y-3">
        <p className="rounded-md border border-amber-300 bg-amber-500/10 px-3 py-2 text-xs text-amber-800" data-testid="legacy-snapshot-label">
          {LEGACY_SNAPSHOT_LABEL}. Recompute the period to replace it with amounts summed from accepted returns.
        </p>
        {!ratios.length ? (
          <p className="text-sm text-muted-foreground">No figures were stored for this period.</p>
        ) : (
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Metric</TableHead>
                  <TableHead>Method</TableHead>
                  <TableHead className="text-right">Contributors</TableHead>
                  <TableHead className="text-right">Gross</TableHead>
                  <TableHead className="text-right">Eliminated</TableHead>
                  <TableHead className="text-right">Consolidated</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {ratios.map((r) => (
                  <TableRow key={r.ratio_key}>
                    <TableCell className="font-medium">{r.label || r.ratio_key}</TableCell>
                    <TableCell><Badge variant="outline" className="text-[11px]">{r.method}</Badge></TableCell>
                    <TableCell className="text-right font-mono text-xs">{r.contributors}</TableCell>
                    <TableCell className="text-right font-mono text-xs">{formatRatioValue(r.gross_value, r.display_format)}</TableCell>
                    <TableCell className="text-right font-mono text-xs">{formatAmount(r.eliminated)}</TableCell>
                    <TableCell className="text-right font-mono text-sm font-semibold">{formatRatioValue(r.value, r.display_format)}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
        )}
      </div>
    );
  }

  const warnings = run.warnings ?? [];
  const notSummed = (run.members ?? []).filter((m) => m.status !== 'summed');

  return (
    <div className="space-y-5">
      <p className="text-xs text-muted-foreground">
        Run {run.run_number}
        {run.period_end ? ` · period ending ${run.period_end}` : ''}
        {` · computed ${formatDateTime(run.computed_at)}`}
        {' · from each member\'s latest accepted return'}
      </p>

      {warnings.length > 0 && (
        <div className="space-y-1 rounded-md border border-amber-300 bg-amber-500/10 px-3 py-2" data-testid="run-warnings">
          <p className="flex items-center gap-2 text-xs font-medium text-amber-800">
            <AlertTriangle className="h-3.5 w-3.5" />{warnings.length} warning{warnings.length === 1 ? '' : 's'} on this run
          </p>
          <ul className="list-disc space-y-0.5 pl-5 text-xs text-amber-800">
            {warnings.map((w, i) => <li key={`${w.code}-${i}`}>{runWarningText(w)}</li>)}
          </ul>
        </div>
      )}

      <div className="space-y-2">
        <h3 className="text-sm font-semibold">Consolidated amounts</h3>
        {!run.amounts?.length ? (
          <p className="text-sm text-muted-foreground">No reported amounts were found in the members&apos; accepted returns for this period.</p>
        ) : (
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Amount</TableHead>
                  <TableHead className="text-right">Gross</TableHead>
                  <TableHead className="text-right">Eliminated</TableHead>
                  <TableHead className="text-right">Consolidated</TableHead>
                  <TableHead>Members counted</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {run.amounts.map((a) => {
                  const detail = unavailableDetail(a);
                  return (
                    <TableRow key={a.code}>
                      <TableCell className="font-medium">
                        {a.label || a.code}
                        <span className="ml-2 font-mono text-[11px] text-muted-foreground">{a.code}</span>
                      </TableCell>
                      {detail ? (
                        <TableCell colSpan={3} className="text-xs text-amber-800">{detail}</TableCell>
                      ) : (
                        <>
                          <TableCell className="text-right font-mono text-xs">{formatRunAmount(a.gross, a.currency)}</TableCell>
                          <TableCell className="text-right font-mono text-xs">
                            {a.eliminate ? formatRunAmount(a.eliminated, a.currency) : '—'}
                            {a.eliminate && (a.exposure_types ?? []).length > 0 && (
                              <span className="ml-1 text-[11px] text-muted-foreground">({(a.exposure_types ?? []).join(', ')})</span>
                            )}
                          </TableCell>
                          <TableCell className="text-right font-mono text-sm font-semibold">{formatRunAmount(a.value, a.currency)}</TableCell>
                        </>
                      )}
                      <TableCell className="text-xs text-muted-foreground">
                        {(a.contributors ?? []).map((c) => (
                          Number(c.weight) === 1 ? `${c.name ?? 'Unknown member'}` : `${c.name ?? 'Unknown member'} (${Math.round(Number(c.weight) * 10000) / 100}%)`
                        )).join(', ') || '—'}
                      </TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          </div>
        )}
      </div>

      <div className="space-y-2">
        <h3 className="text-sm font-semibold">Ratios</h3>
        <p className="text-xs text-muted-foreground">Recalculated from the consolidated amounts with the same formulas as a single return. No ratio is averaged.</p>
        {!run.ratios?.length ? (
          <p className="text-sm text-muted-foreground">No ratio could be calculated: the amounts its formula needs were not reported.</p>
        ) : (
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Ratio</TableHead>
                  <TableHead>Formula</TableHead>
                  <TableHead>Inputs</TableHead>
                  <TableHead className="text-right">Consolidated</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {run.ratios.map((r) => {
                  const detail = unavailableDetail(r);
                  return (
                    <TableRow key={r.ratio_key}>
                      <TableCell className="font-medium">{r.label || r.ratio_key}</TableCell>
                      <TableCell className="font-mono text-[11px] text-muted-foreground">{r.expression || '—'}</TableCell>
                      <TableCell className="text-xs text-muted-foreground">
                        {(r.inputs ?? []).map((i) => `${i.label || i.code}: ${formatRunAmount(i.value)}`).join(' · ') || '—'}
                      </TableCell>
                      <TableCell className="text-right">
                        {detail
                          ? <span className="text-xs text-amber-800">{detail}</span>
                          : <span className="font-mono text-sm font-semibold">{formatRatioValue(r.value, r.display_format)}</span>}
                      </TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          </div>
        )}
      </div>

      {notSummed.length > 0 && (
        <div className="space-y-1">
          <h3 className="text-sm font-semibold">Members not summed</h3>
          <ul className="space-y-0.5 text-xs text-muted-foreground">
            {notSummed.map((m) => <li key={m.licensee_id}>{m.name ?? 'Unknown member'} — {runMemberStatusLabel(m.status)}</li>)}
          </ul>
        </div>
      )}
    </div>
  );
}
