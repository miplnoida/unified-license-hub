import { beforeEach, describe, expect, it, vi } from 'vitest';
import { applicationTriageUpdate } from '@/lib/applicationGovernedOps';

const rpc = vi.hoisted(() => vi.fn());
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc } }));
beforeEach(() => rpc.mockReset());

describe('Application assignment result used by the detail page and queue', () => {
  it('reports success only when every selected application was updated', async () => {
    rpc.mockResolvedValue({ data: { success: true, updated: 2 }, error: null });
    await expect(applicationTriageUpdate({ applicationIds: ['a', 'b'], assignedTo: 'officer' })).resolves.toEqual({ success: true, updated: 2 });
    expect(rpc).toHaveBeenCalledWith('application_triage_update', {
      _application_ids: ['a', 'b'], _priority: null, _priority_reason: null, _assigned_to: 'officer',
    });
  });
  it.each([0, 1])('does not report a two-request assignment as successful when only %i were updated', async updated => {
    rpc.mockResolvedValue({ data: { success: true, updated }, error: null });
    await expect(applicationTriageUpdate({ applicationIds: ['a', 'b'], assignedTo: 'officer' })).rejects.toThrow('Not all selected requests were updated');
  });
  it('preserves the server refusal instead of showing success', async () => {
    rpc.mockResolvedValue({ data: null, error: { message: 'Application management authority required' } });
    await expect(applicationTriageUpdate({ applicationIds: ['a'], assignedTo: 'officer' })).rejects.toThrow('Application management authority required');
  });
});