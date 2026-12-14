import { beforeEach, describe, expect, it, vi } from 'vitest';
const h = vi.hoisted(() => ({ rpc: vi.fn() }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: h.rpc } }));
import { APPLICATION_LOCKED_MESSAGE, fetchApplicationActionStates, requireApplicationAction } from '@/lib/applicationActionPolicy';

beforeEach(() => h.rpc.mockReset());
describe('fresh application action checks', () => {
  it('uses one caller-scoped request and deduplicates IDs', async () => {
    h.rpc.mockResolvedValue({ data: { a: { can_edit: true, can_cancel: true } }, error: null });
    await fetchApplicationActionStates(['a', 'a', 'b']);
    expect(h.rpc).toHaveBeenCalledWith('application_applicant_action_states', { _application_ids: ['a', 'b'] });
  });
  it('does not query an empty population', async () => {
    expect(await fetchApplicationActionStates([])).toEqual({});
    expect(h.rpc).not.toHaveBeenCalled();
  });
  it('refuses a stale-tab save after the server locks the application', async () => {
    h.rpc.mockResolvedValueOnce({ data: { a: { can_edit: true } }, error: null });
    await requireApplicationAction('a', 'can_edit');
    h.rpc.mockResolvedValueOnce({ data: { a: { can_edit: false } }, error: null });
    await expect(requireApplicationAction('a', 'can_edit')).rejects.toThrow(APPLICATION_LOCKED_MESSAGE);
    expect(h.rpc).toHaveBeenCalledTimes(2);
  });
  it('refuses cancellation of a paid application even if completion remains allowed', async () => {
    h.rpc.mockResolvedValue({ data: { a: { can_edit: false, can_cancel: false, can_complete: true } }, error: null });
    await expect(requireApplicationAction('a', 'can_cancel')).rejects.toThrow(APPLICATION_LOCKED_MESSAGE);
  });
  it('fails closed on an unreadable record', async () => {
    h.rpc.mockResolvedValue({ data: {}, error: null });
    await expect(requireApplicationAction('a', 'can_edit')).rejects.toThrow(APPLICATION_LOCKED_MESSAGE);
  });
  it('propagates failed reads rather than granting authority', async () => {
    h.rpc.mockResolvedValue({ data: null, error: { message: 'Permission check unavailable' } });
    await expect(requireApplicationAction('a', 'can_cancel')).rejects.toThrow('Permission check unavailable');
  });
});