/**
 * Offsite review — the information the review is based on: the institution's
 * published prudential rating and the returns it filed for the period under
 * review. Read only; both sources keep their own access rules.
 */
import { useQuery } from '@tanstack/react-query';
import { Link } from 'react-router-dom';
import { supabase } from '@/integrations/supabase/client';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { useCan } from '@/hooks/useCan';

const day = (d?: string | null) => (d ? String(d).slice(0, 10) : '—');

export function OffsiteReviewInformation({
  examinationId,
  periodStart,
  periodEnd,
}: {
  examinationId: string;
  periodStart?: string | null;
  periodEnd?: string | null;
}) {
  const canOpenReturns = useCan('returns_management', 'view');
  const info = useQuery({
    queryKey: ['examination-review-information', examinationId],
    enabled: !!examinationId,
    retry: false,
    queryFn: async () => {
      const { data, error } = await (supabase as any).rpc('examination_review_information', { _examination_id: examinationId });
      if (error) throw new Error(error.message);
      return (data ?? {}) as { rating: any | null; returns: any[] };
    },
  });
  const risk = info; const returns = info;
  const current = info.data?.rating ?? null;
  const all = (info.data?.returns ?? []) as any[];
  const inPeriod = all.filter((r) => {
    const end = r.period_end;
    if (!end) return false;
    return (!periodStart || end >= periodStart) && (!periodEnd || end <= periodEnd);
  });
  const shown = (inPeriod.length ? inPeriod : all).slice(0, 8);

  return (
    <Card data-testid="offsite-review-information">
      <CardHeader className="pb-3">
        <CardTitle className="text-base">Information for this review</CardTitle>
        <p className="text-xs text-muted-foreground">
          The published prudential rating and the returns filed by the institution. Record your assessment in a
          workpaper and raise a finding where a return shows a concern.
        </p>
      </CardHeader>
      <CardContent className="grid gap-4 md:grid-cols-3">
        <div className="rounded-md border p-3">
          <p className="text-xs text-muted-foreground">Published prudential rating</p>
          {risk.isLoading ? (
            <p className="text-sm mt-1">Loading…</p>
          ) : risk.isError ? (
            <p className="text-sm mt-1 text-destructive">The published rating could not be loaded.</p>
          ) : current ? (
            <>
              <p className="text-lg font-semibold mt-1">{current.overall_rating ?? '—'}</p>
              <p className="text-xs text-muted-foreground">
                Approved {day(current.approved_at)} · assessment period {day(current.period_start)} to {day(current.period_end)}
              </p>
            </>
          ) : (
            <p className="text-sm mt-1">No rating has been published for this institution.</p>
          )}
        </div>
        <div className="md:col-span-2 rounded-md border p-3">
          <p className="text-xs text-muted-foreground">
            {inPeriod.length
              ? `Returns for the period under review (${day(periodStart)} to ${day(periodEnd)})`
              : 'Most recent returns (none fall inside the period under review)'}
          </p>
          {returns.isLoading ? (
            <p className="text-sm mt-1">Loading…</p>
          ) : returns.isError ? (
            <p className="text-sm mt-1 text-destructive">The institution's returns could not be loaded.</p>
          ) : shown.length === 0 ? (
            <p className="text-sm mt-1">No returns are recorded for this institution.</p>
          ) : (
            <ul className="mt-2 divide-y text-sm">
              {shown.map((r) => (
                <li key={r.id} className="flex flex-wrap items-center justify-between gap-2 py-1.5">
                  <span>
                    {canOpenReturns ? (
                      <Link to={`/returns/filings/${r.id}`} className="font-medium text-primary hover:underline">
                        {r.filing_reference ?? 'Return'}
                      </Link>
                    ) : (
                      <span className="font-medium">{r.filing_reference ?? 'Return'}</span>
                    )}
                    <span className="text-muted-foreground">
                      {' '}· {r.return_name ?? 'Return'} · period ending {day(r.period_end)}
                    </span>
                  </span>
                  <Badge variant="outline">{String(r.status ?? '').replace(/_/g, ' ').toLowerCase()}</Badge>
                </li>
              ))}
            </ul>
          )}
        </div>
      </CardContent>
    </Card>
  );
}
