/**
 * DEF-E4-19 regression. When activity-log filters change quickly, an older, slower
 * answer must never replace the result of the newest filter.
 */
import { describe, expect, it, vi, beforeEach } from 'vitest';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';

type Answer = { data: unknown[]; count: number; error: null | { message: string } };
const pending = vi.hoisted(() => [] as Array<{ filters: Record<string, unknown>; resolve: (a: Answer) => void }>);

vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    from: (table: string) => {
      const filters: Record<string, unknown> = {};
      let settle: (a: Answer) => void = () => undefined;
      const answer = new Promise<Answer>((resolve) => { settle = resolve; });
      if (table === 'audit_logs') pending.push({ filters, resolve: settle });
      else settle({ data: [], count: 0, error: null });
      const query: any = {
        select: () => query,
        order: () => query,
        range: () => query,
        in: () => query,
        eq: (k: string, v: unknown) => { filters[`eq:${k}`] = v; return query; },
        gte: (k: string, v: unknown) => { filters[`gte:${k}`] = v; return query; },
        lte: (k: string, v: unknown) => { filters[`lte:${k}`] = v; return query; },
        then: (ok: any, fail: any) => answer.then(ok, fail),
      };
      return query;
    },
  },
}));

vi.mock('@/components/layout/DashboardLayout', () => ({
  DashboardLayout: ({ children }: { children: React.ReactNode }) => <div>{children}</div>,
}));

import AuditLogs from '@/pages/admin/AuditLogs';

const row = (entityId: string) => ({
  id: entityId, user_id: null, action: 'role_updated', entity_type: 'other', entity_id: entityId,
  metadata: null, old_value: null, new_value: null, created_at: '2026-12-01T10:00:00Z',
});
const STALE = 'stale000-0000-0000-0000-000000000000';
const FRESH = 'fresh000-0000-0000-0000-000000000000';

describe('activity log: rapid filter changes (DEF-E4-19)', () => {
  beforeEach(() => { pending.length = 0; });

  it('ignores a slower earlier answer that arrives after the newest filter result', async () => {
    render(<MemoryRouter><AuditLogs /></MemoryRouter>);
    await waitFor(() => expect(pending).toHaveLength(1));

    fireEvent.change(screen.getByPlaceholderText('From'), { target: { value: '2026-12-01' } });
    await waitFor(() => expect(pending).toHaveLength(2));
    expect(pending[0].filters['gte:created_at']).toBeUndefined();
    expect(pending[1].filters['gte:created_at']).toBe('2026-12-01');

    // Newest request answers first, the superseded one afterwards.
    await act(async () => { pending[1].resolve({ data: [row(FRESH)], count: 1, error: null }); });
    await waitFor(() => expect(screen.getByText('#fresh000')).toBeInTheDocument());
    await act(async () => { pending[0].resolve({ data: [row(STALE)], count: 1, error: null }); });

    expect(screen.getByText('#fresh000')).toBeInTheDocument();
    expect(screen.queryByText('#stale000')).not.toBeInTheDocument();
  });

  it('a superseded request that fails cannot show an error over the newest result', async () => {
    render(<MemoryRouter><AuditLogs /></MemoryRouter>);
    await waitFor(() => expect(pending).toHaveLength(1));
    fireEvent.change(screen.getByPlaceholderText('From'), { target: { value: '2026-12-01' } });
    await waitFor(() => expect(pending).toHaveLength(2));

    await act(async () => { pending[1].resolve({ data: [row(FRESH)], count: 1, error: null }); });
    await waitFor(() => expect(screen.getByText('#fresh000')).toBeInTheDocument());
    await act(async () => { pending[0].resolve({ data: [], count: 0, error: { message: 'superseded request failed' } }); });

    expect(screen.queryByText(/superseded request failed/)).not.toBeInTheDocument();
    expect(screen.getByText('#fresh000')).toBeInTheDocument();
  });
});
