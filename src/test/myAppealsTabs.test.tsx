import { describe, expect, it, vi } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { MemoryRouter } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';

vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => <div>{children}</div> }));
vi.mock('@/components/shared/PageHeader', () => ({ PageHeader: ({ title }: any) => <h1>{title}</h1> }));
vi.mock('@/components/appeals/AppealTimeline', () => ({ AppealTimeline: () => <div>timeline</div> }));
vi.mock('@/components/appeals/LodgeAppealDialog', () => ({ LodgeAppealDialog: () => null }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: { id: 'u1' } }) }));
vi.mock('@/hooks/useLicenseAppeals', () => ({
  useLicenseAppeals: () => ({
    isLoading: false,
    data: [
      { id: '1', appeal_reference: 'APL-2026-000002', status: 'submitted', application_id: 'a', filed_at: '2026-12-16T04:29:05Z', grounds: 'g' },
      { id: '2', appeal_reference: 'APL-2025-000001', status: 'decided', decision: 'dismissed', application_id: 'b', filed_at: '2025-03-01T10:00:00Z', decided_at: '2025-04-01T10:00:00Z', grounds: 'g' },
    ],
  }),
}));
vi.mock('@/integrations/supabase/client', () => {
  const refused = [
    { id: 'a', application_number: 'APP-2026-002049', rejected_at: '2026-12-16T04:27:05Z', updated_at: null, regulator_id: null },
    { id: 'c', application_number: 'APP-2024-000007', rejected_at: '2024-01-01T00:00:00Z', updated_at: null, regulator_id: null },
  ];
  const builder: any = {
    select: () => builder, eq: () => builder,
    order: () => Promise.resolve({ data: refused, error: null }),
    in: () => Promise.resolve({ data: [{ id: 'a', application_number: 'APP-2026-002049' }], error: null }),
  };
  return { supabase: { from: () => builder } };
});

import MyAppeals from '@/pages/appeals/MyAppeals';

describe('My Appeals tabs', () => {
  it('shows decided appeals and closed-window refusals under History', async () => {
    render(
      <QueryClientProvider client={new QueryClient()}>
        <MemoryRouter><MyAppeals /></MemoryRouter>
      </QueryClientProvider>,
    );
    await waitFor(() => expect(screen.getByRole('tab', { name: 'Current (1)' })).toBeInTheDocument());
    expect(screen.getByText('APL-2026-000002')).toBeInTheDocument();
    expect(screen.queryByText('APL-2025-000001')).not.toBeInTheDocument();

    await userEvent.click(screen.getByRole('tab', { name: 'History (3)' }));
    expect(screen.getByText('APL-2026-000002')).toBeInTheDocument();
    expect(screen.getByText('APL-2025-000001')).toBeInTheDocument();
    expect(screen.getByText('Not appealed')).toBeInTheDocument();
    expect(screen.getByText(/Appeal window closed on 2024-01-31/)).toBeInTheDocument();
  });
});
