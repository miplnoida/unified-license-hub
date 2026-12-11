import { Link } from 'react-router-dom';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Skeleton } from '@/components/ui/skeleton';

export interface StatusBreakdownItem {
  label: string;
  value: number;
  /** The count could not be loaded: shown as "Unavailable" and left out of the total. */
  unavailable?: boolean;
  tone?: 'default' | 'primary' | 'success' | 'warning' | 'destructive';
  /** Optional drill-down link. When set, the item becomes clickable. */
  to?: string;
}

const toneBar: Record<NonNullable<StatusBreakdownItem['tone']>, string> = {
  default: 'bg-muted-foreground/40',
  primary: 'bg-primary',
  success: 'bg-emerald-500',
  warning: 'bg-amber-500',
  destructive: 'bg-destructive',
};

export function StatusBreakdownCard({
  title, items, loading, total,
}: {
  title: string;
  items: StatusBreakdownItem[];
  loading?: boolean;
  total?: number;
}) {
  const max = Math.max(1, ...(items.map(i => i.value)));
  const sum = total ?? items.reduce((a, i) => a + i.value, 0);
  const pct = (v: number) => (sum > 0 ? Math.round((v / sum) * 100) : 0);
  return (
    <Card className="h-full">
      <CardHeader className="pb-2">
        <CardTitle className="text-sm flex items-center justify-between">
          <span>{title}</span>
          <span className="text-xs font-normal text-muted-foreground tabular-nums">{loading ? '' : sum.toLocaleString()}</span>
        </CardTitle>
      </CardHeader>
      <CardContent className="space-y-2">
        {loading ? (
          [...Array(4)].map((_, i) => <Skeleton key={i} className="h-5 w-full" />)
        ) : items.length === 0 ? (
          <p className="text-xs text-muted-foreground py-2">No data.</p>
        ) : (
          <>
            {sum > 0 && (
              <div className="flex h-2 w-full rounded-full overflow-hidden bg-muted mb-3" title={`${sum.toLocaleString()} total`}>
                {items.filter((it) => it.value > 0).map((it) => (
                  <div
                    key={it.label}
                    className={toneBar[it.tone ?? 'primary']}
                    style={{ width: `${pct(it.value)}%`, height: '100%' }}
                    title={`${it.label}: ${it.value.toLocaleString()} (${pct(it.value)}%)`}
                  />
                ))}
              </div>
            )}
            {items.map((it) => {
              const body = (
                <>
                  <div className="flex items-center justify-between text-xs">
                    <span className="text-muted-foreground capitalize">{it.label}</span>
                    <span className="tabular-nums font-medium">
                      {it.unavailable ? 'Unavailable' : it.value.toLocaleString()}
                      {!it.unavailable && <span className="text-muted-foreground font-normal ml-1">({pct(it.value)}%)</span>}
                    </span>
                  </div>
                  <div className="h-1.5 w-full rounded-full bg-muted overflow-hidden">
                    <div
                      className={toneBar[it.tone ?? 'primary']}
                      style={{ width: `${(it.value / max) * 100}%`, height: '100%' }}
                    />
                  </div>
                </>
              );
              return it.to ? (
                <Link
                  key={it.label}
                  to={it.to}
                  className="block space-y-1 rounded-sm -mx-1 px-1 py-0.5 hover:bg-muted/60 focus:bg-muted/60 focus:outline-none"
                >
                  {body}
                </Link>
              ) : (
                <div key={it.label} className="space-y-1">{body}</div>
              );
            })}
          </>
        )}
      </CardContent>
    </Card>
  );
}
