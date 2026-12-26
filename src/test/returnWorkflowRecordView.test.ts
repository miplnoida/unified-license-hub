import { beforeEach, describe, expect, it, vi } from 'vitest';
const client = vi.hoisted(() => ({ rpc: vi.fn(), from: vi.fn() }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: client }));
import { resolveReturnWorkflow } from '@/lib/returnWorkflowResolver';

describe('return workflow is resolved through its authorised record', () => {
  beforeEach(() => vi.clearAllMocks());
  it('uses only the scoped response without reading configuration or trusting a saved workflow id', async () => {
    client.rpc.mockResolvedValue({ data: { enabled: true, reason: 'enabled', global_review_enabled: true, workflow_id: 'active', step_count: 2 }, error: null });
    expect(await resolveReturnWorkflow({ return: { id: 'return-1', workflow_id: 'stale' } })).toEqual({ enabled: true, reason: 'enabled', globalReviewEnabled: true, matchedWorkflowId: 'active', stepCount: 2 });
    expect(client.rpc).toHaveBeenCalledWith('return_workflow_view', { _return_id: 'return-1' });
    expect(client.from).not.toHaveBeenCalled();
  });
  it('does not turn an access refusal or outage into no workflow', async () => {
    client.rpc.mockResolvedValue({ data: null, error: { message: 'Return is outside your scope.' } });
    await expect(resolveReturnWorkflow({ return: { id: 'return-2' } })).rejects.toThrow('outside your scope');
  });
  it('rejects an incomplete answer rather than permitting a default approval path', async () => {
    client.rpc.mockResolvedValue({ data: { enabled: false }, error: null });
    await expect(resolveReturnWorkflow({ return: { id: 'return-3' } })).rejects.toThrow('Unable to load');
  });
});