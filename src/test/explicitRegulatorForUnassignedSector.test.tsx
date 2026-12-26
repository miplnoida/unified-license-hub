import { describe, it, expect, vi, beforeEach } from 'vitest';
import { renderHook, waitFor } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import type { ReactNode } from 'react';

const APEX = { id: 'apex', name: 'Apex' };
const SAINT_LUCIA = { id: 'sl', name: 'Saint Lucia' };
const context = vi.fn();
let active = [APEX, SAINT_LUCIA];
let mandates: Record<string, unknown>[] = [];
vi.mock('@/hooks/useOperatingStructure', () => ({
  sectorRegulatorContext: (...a: unknown[]) => context(...a),
  useActiveRegulators: () => ({ data: active }),
  useRegulatorMandates: () => ({ data: { mandates } }),
  useSubSectors: () => ({ data: [] }),
  useSupervisedEntities: () => ({ data: [] }),
  useSectors: () => ({ data: [
    { id: 'real-estate', regulator_id: null }, { id: 'education', regulator_id: 'apex' }, { id: 'credit-unions', regulator_id: 'sl' },
  ] }),
}));
import { useRegulatorResolution } from '@/components/admin/operating-structure/regulatorResolution';

const wrapper = ({ children }: { children: ReactNode }) => (
  <QueryClientProvider client={new QueryClient()}>{children}</QueryClientProvider>
);
const resolve = (values: string[], explicitRegulatorId?: string) => renderHook(
  () => useRegulatorResolution({ appliesTo: 'sector', values, userId: 'person', functionId: 'licensing', explicitRegulatorId }), { wrapper });

describe('a sector with no regulator of its own', () => {
  beforeEach(() => { active = [APEX, SAINT_LUCIA]; context.mockReset(); context.mockResolvedValue({ regulator_id: null, problem: 'works for more than one' }); });
  it('takes the regulator of the licensing responsibility being edited', () => {
    expect(resolve(['education', 'real-estate'], 'apex').result.current.resolved).toEqual(APEX);
    expect(context).not.toHaveBeenCalled();
  });
  it('is refused with another regulator’s sector', () => {
    expect(resolve(['credit-unions', 'real-estate'], 'apex').result.current).toMatchObject({ resolved: null, notConfigured: true });
  });
  it('is refused when that regulator is not active', () => {
    active = [SAINT_LUCIA];
    expect(resolve(['real-estate'], 'apex').result.current).toMatchObject({ resolved: null, notConfigured: true });
  });
  it('is not worked out from other sectors when nothing explicit is chosen', async () => {
    const { result } = resolve(['education', 'real-estate']);
    await waitFor(() => expect(result.current.reason).toBe('works for more than one'));
    expect(result.current.resolved).toBeNull();
  });
});

describe('a whole-regulator mandate', () => {
  const whole = { regulator_id: 'sl', regulatory_function_id: 'licensing', sector_id: null, status: 'active' };
  it('never takes another regulator’s sector', () => {
    mandates = [whole];
    expect(resolve(['education']).result.current.resolved).toEqual(APEX);
    expect(resolve(['credit-unions']).result.current.resolved).toEqual(SAINT_LUCIA);
  });
  it('that names the sector is still honoured', () => {
    mandates = [{ ...whole, sector_id: 'education' }];
    expect(resolve(['education']).result.current.resolved).toEqual(SAINT_LUCIA);
  });
});
