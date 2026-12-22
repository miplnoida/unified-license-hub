import { describe, expect, it } from 'vitest';
import { buildStatutoryBulletin } from '../../supabase/functions/_shared/report-generator';

/** Minimal stand-in for the data client: records the filters each count applies. */
function fakeClient(tables: Record<string, Array<Record<string, any>>>, failing: string[] = []) {
  return {
    from(table: string) {
      let rows = tables[table] ?? [];
      const q: any = {
        select: () => q,
        limit: () => q,
        not: (col: string, _op: string, _v: null) => { rows = rows.filter((r) => r[col] != null); return q; },
        gte: (col: string, v: string) => { rows = rows.filter((r) => r[col] >= v); return q; },
        lte: (col: string, v: string) => { rows = rows.filter((r) => r[col] <= v); return q; },
        eq: (col: string, v: any) => { rows = rows.filter((r) => r[col] === v); return q; },
        in: (col: string, v: any[]) => { rows = rows.filter((r) => v.includes(r[col])); return q; },
        then: (resolve: any) =>
          resolve(failing.includes(table)
            ? { count: null, data: null, error: { message: 'refused' } }
            : { count: rows.length, data: rows, error: null }),
      };
      return q;
    },
  };
}

const applications = [
  { id: 1, submitted_at: '2026-02-01', approved_at: '2026-03-01', rejected_at: null },
  { id: 2, submitted_at: '2026-02-02', approved_at: null, rejected_at: '2026-03-05' },
  { id: 3, submitted_at: '2026-02-03', approved_at: null, rejected_at: null },
  { id: 4, submitted_at: null, approved_at: null, rejected_at: null },
];
const value = (rows: any[], metric: string) => rows.find((r) => r.metric === metric);

describe('statutory bulletin figures', () => {
  it('counts an application as approved or rejected only when that decision is recorded', async () => {
    const rows = await buildStatutoryBulletin(fakeClient({ applications }), {});
    expect(value(rows, 'Applications received').value).toBe(3);
    expect(value(rows, 'Applications approved').value).toBe(1);
    expect(value(rows, 'Applications rejected').value).toBe(1);
    expect(value(rows, 'Applications approved').basis).toBe('all recorded');
  });

  it('limits event counts to the chosen period', async () => {
    const rows = await buildStatutoryBulletin(fakeClient({ applications }), { dateFrom: '2026-03-02', dateTo: '2026-03-31' });
    expect(value(rows, 'Applications approved').value).toBe(0);
    expect(value(rows, 'Applications rejected').value).toBe(1);
    expect(value(rows, 'Applications rejected').basis).toBe('in period');
  });

  it('reports a failed read as unavailable, never as zero', async () => {
    const rows = await buildStatutoryBulletin(fakeClient({ applications }, ['complaints']), {});
    expect(value(rows, 'Complaints received').value).toBeNull();
    expect(value(rows, 'Complaints received').basis).toBe('unavailable');
  });
});
