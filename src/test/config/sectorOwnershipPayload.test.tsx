import { renderHook, act } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { beforeEach, describe, expect, it, vi } from 'vitest';
const save = vi.hoisted(() => vi.fn(async () => ({})));
vi.mock('@/lib/configWriter', () => ({ configSave: save, configRetire: vi.fn(), toConfigWriteError: vi.fn() }));
import { useMasterMutations } from '@/hooks/useMasterConfig';
function setup() {
  const client = new QueryClient({ defaultOptions: { mutations: { retry: false } } });
  return renderHook(() => useMasterMutations(), { wrapper: ({ children }) => <QueryClientProvider client={client}>{children}</QueryClientProvider> });
}
beforeEach(() => save.mockClear());
describe('Governed sector ownership payload', () => {
  it('creates unassigned when the caller supplies no regulator', async () => {
    const { result } = setup(); await act(() => result.current.upsertSector.mutateAsync({ name: 'Cooperative Finance', status: 'active' }));
    expect(save).toHaveBeenCalledWith('sectors', { name: 'Cooperative Finance', status: 'active', regulator_id: null }, expect.objectContaining({ id: null }));
  });
  it('preserves existing ownership by omitting it on edit', async () => {
    const { result } = setup(); await act(() => result.current.upsertSector.mutateAsync({ id: 'sector-1', name: 'Credit Unions', status: 'active' }));
    expect(save).toHaveBeenCalledWith('sectors', { name: 'Credit Unions', status: 'active' }, expect.objectContaining({ id: 'sector-1' }));
  });
  it.each([null, 'regulator-2'])('retains explicit ownership changes from other callers: %s', async regulator_id => {
    const { result } = setup(); await act(() => result.current.upsertSector.mutateAsync({ id: 'sector-1', name: 'Credit Unions', status: 'active', regulator_id }));
    expect(save).toHaveBeenCalledWith('sectors', { name: 'Credit Unions', status: 'active', regulator_id }, expect.objectContaining({ id: 'sector-1' }));
  });
});
