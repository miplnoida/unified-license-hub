import React from 'react';
import { renderHook, waitFor } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { useWorkflowTotalSla } from '@/hooks/useWorkflowTotalSla';

const { rows } = vi.hoisted(() => ({ rows: {} as Record<string, unknown[]> }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: {
  from: (table: string) => {
    const chain = {
      select: () => chain, eq: () => chain, in: () => chain,
      then: (resolve: (result: unknown) => unknown) => Promise.resolve({ data: rows[table] ?? [], error: null }).then(resolve),
    };
    return chain;
  },
} }));

afterEach(() => vi.restoreAllMocks());

describe('workflow total SLA read-back', () => {
  it('reads a configured 72h budget without substituting 8h elapsed, on reload too', async () => {
    vi.spyOn(Date, 'now').mockReturnValue(new Date('2026-12-09T08:00:00Z').getTime());
    rows.workflow_instances = [{ id: 'instance', workflow_id: 'workflow', entity_id: 'application', status: 'active', started_at: '2026-12-09T00:00:00Z' }];
    rows.applications = [{ id: 'application', submitted_at: '2026-12-09T00:00:00Z' }];
    rows.approval_steps = [{ id: 'initial', workflow_id: 'workflow', sla_hours: 72 }];
    rows.sla_stage_instances = [{ workflow_instance_id: 'instance', step_id: 'initial', sla_hours: 72, started_at: '2026-12-09T00:00:00Z' }];
    for (let load = 0; load < 2; load += 1) {
      const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
      const wrapper = ({ children }: { children: React.ReactNode }) => <QueryClientProvider client={client}>{children}</QueryClientProvider>;
      const hook = renderHook(() => useWorkflowTotalSla({ entityType: 'application', entityIds: ['application'] }), { wrapper });
      await waitFor(() => expect(hook.result.current.isLoading).toBe(false));
      expect(hook.result.current.byEntityId.get('application')).toMatchObject({ configuredHours: 72, totalHours: 8, configuredStepCount: 1, hasMissingSla: false });
      hook.unmount();
      client.clear();
    }
  });
});