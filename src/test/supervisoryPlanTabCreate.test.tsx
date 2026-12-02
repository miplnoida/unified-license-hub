import { describe, expect, it, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { describeSupervisoryPlanRefusal } from '@/lib/supervisoryPlanRefusal';

const rpc = vi.fn();
const toastError = vi.fn();
const toastSuccess = vi.fn();

vi.mock('sonner', () => ({ toast: { error: (m: string) => toastError(m), success: (m: string) => toastSuccess(m), info: vi.fn() } }));
vi.mock('@/integrations/supabase/client', () => {
  const chain: any = {};
  for (const k of ['select', 'eq', 'order', 'limit', 'contains', 'in']) chain[k] = () => chain;
  chain.maybeSingle = async () => ({ data: null, error: null });
  chain.then = (resolve: any) => resolve({ data: [], error: null });
  return { supabase: { from: () => chain, rpc: (...a: unknown[]) => rpc(...a) } };
});

async function openTab() {
  const { default: SupervisoryPlanTab } = await import('@/components/entity-detail/SupervisoryPlanTab');
  render(<MemoryRouter><SupervisoryPlanTab entityId="entity-1" /></MemoryRouter>);
  return screen.findByRole('button', { name: /Create Supervisory Plan/i });
}

describe('entity supervisory plan creation (DEF-E3-81)', () => {
  beforeEach(() => { rpc.mockReset(); toastError.mockReset(); toastSuccess.mockReset(); });

  it('uses the governed creation operation, never the retired one', async () => {
    rpc.mockResolvedValue({ data: { id: 'plan-1', reference: 'SP-2026-00042' }, error: null });
    fireEvent.click(await openTab());
    await waitFor(() => expect(rpc).toHaveBeenCalled());
    expect(rpc.mock.calls[0][0]).toBe('supervisory_plan_create');
    expect(rpc.mock.calls[0][1]).toMatchObject({ _entity_id: 'entity-1' });
    expect(rpc.mock.calls.some(c => c[0] === 'bootstrap_supervisory_profile')).toBe(false);
    await waitFor(() => expect(toastSuccess).toHaveBeenCalledWith('Supervisory plan SP-2026-00042 created'));
  });

  it('tells the officer when the server refuses', async () => {
    rpc.mockResolvedValue({ data: null, error: { message: 'forbidden: supervisory_spine.create' } });
    fireEvent.click(await openTab());
    await waitFor(() => expect(toastError).toHaveBeenCalledWith('You do not have permission to create a supervisory plan.'));
  });

  it('explains an out-of-scope institution in plain words', () => {
    expect(describeSupervisoryPlanRefusal('entity_out_of_scope')).toMatch(/outside your supervisory responsibilities/);
  });
});
