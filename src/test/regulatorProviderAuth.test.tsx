import { describe, expect, it, vi } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { RegulatorProvider, useRegulator } from '@/contexts/RegulatorContext';

const auth = vi.hoisted(() => ({ user: null as null | { id: string; role: string; isPreLicensee: boolean } }));
const database = vi.hoisted(() => ({ from: vi.fn() }));

vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: auth.user }) }));
vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    from: database.from,
    rpc: vi.fn(),
  },
}));

function ManagedRegulators() {
  const { managedRegulatorsFor, managedReady } = useRegulator();
  return <span>{managedReady ? managedRegulatorsFor('form_management').map(r => r.name).join(', ') : 'not ready'}</span>;
}

function renderProvider(client: QueryClient) {
  return render(
    <QueryClientProvider client={client}>
      <RegulatorProvider><ManagedRegulators /></RegulatorProvider>
    </QueryClientProvider>,
  );
}

describe('RegulatorProvider sign-in loading', () => {
  it('waits for sign-in, then loads active regulators for a Super Admin', async () => {
    const chain = {
      select: vi.fn(),
      eq: vi.fn(),
      order: vi.fn().mockResolvedValue({
        data: [{ id: 'r1', name: 'Regulator One', code: 'R1', status: 'active', settings: {} }],
        error: null,
      }),
    };
    chain.select.mockReturnValue(chain);
    chain.eq.mockReturnValue(chain);
    database.from.mockReturnValue(chain);
    const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
    const view = renderProvider(client);

    expect(database.from).not.toHaveBeenCalled();

    auth.user = { id: 'super-admin', role: 'super_admin', isPreLicensee: false };
    view.rerender(
      <QueryClientProvider client={client}>
        <RegulatorProvider><ManagedRegulators /></RegulatorProvider>
      </QueryClientProvider>,
    );

    await waitFor(() => expect(screen.getByText('Regulator One')).toBeInTheDocument());
    expect(database.from).toHaveBeenCalledWith('regulators');
    expect(chain.eq).toHaveBeenCalledWith('status', 'active');
  });
});
