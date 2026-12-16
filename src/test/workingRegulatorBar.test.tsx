import { beforeEach, describe, expect, it, vi } from 'vitest';
import { fireEvent, render, screen } from '@testing-library/react';
import { WorkingRegulatorBar } from '@/components/layout/WorkingRegulatorBar';

const state = vi.hoisted(() => ({
  regulators: [] as Array<{ id: string; name: string }>,
  managed: [] as Array<{ id: string; name: string }>,
  loadError: null as Error | null,
  retryLoad: vi.fn(),
}));

vi.mock('@/contexts/RegulatorContext', () => ({
  useRegulator: () => ({
    activeRegulatorId: null,
    managedRegulatorsFor: () => state.managed,
    managedReady: true,
    regulators: state.regulators,
    loadError: state.loadError,
    retryLoad: state.retryLoad,
    setActiveRegulator: vi.fn(),
  }),
}));

describe('WorkingRegulatorBar access states', () => {
  beforeEach(() => {
    state.regulators = [];
    state.managed = [];
    state.loadError = null;
    state.retryLoad.mockReset();
  });

  it('reports a failed regulator read instead of denying authority, and retries', () => {
    state.loadError = new Error('read failed');
    render(<WorkingRegulatorBar module="form_management" />);

    expect(screen.getByRole('alert')).toHaveTextContent('Unable to load regulator access.');
    expect(screen.queryByText(/not authorised to manage configuration/)).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: 'Retry' }));
    expect(state.retryLoad).toHaveBeenCalledOnce();
  });

  it('does not call an empty regulator list an authority refusal', () => {
    render(<WorkingRegulatorBar module="form_management" />);

    expect(screen.getByTestId('working-regulator-none')).toHaveTextContent('No active regulators are available.');
    expect(screen.queryByText(/not authorised to manage configuration/)).toBeNull();
  });

  it('keeps the authority refusal for a loaded list with no managed regulator', () => {
    state.regulators = [{ id: 'r1', name: 'Regulator One' }];
    render(<WorkingRegulatorBar module="form_management" />);

    expect(screen.getByTestId('working-regulator-none')).toHaveTextContent('not authorised to manage configuration');
  });
});
