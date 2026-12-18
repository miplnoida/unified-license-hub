import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';

const rpc = vi.fn();
const from = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({
  supabase: { rpc: (...a: unknown[]) => rpc(...a), from: (...a: unknown[]) => from(...a) },
}));

import { ActivityTab } from '@/components/applications/ActivityTab';
import { describeApplicantActivity } from '@/lib/applicantActivity';

function renderTab() {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <ActivityTab applicationId="app-1" applicantView />
    </QueryClientProvider>,
  );
}

describe('applicant Activity tab', () => {
  beforeEach(() => {
    rpc.mockReset();
    from.mockReset();
  });

  it('shows approval and payment verification steps without reading staff audit records', async () => {
    rpc.mockResolvedValue({
      data: [
        { id: '4', action: 'application.approved', created_at: '2026-12-18T07:53:56Z', actor_kind: 'regulator', review_level: null },
        { id: '3', action: 'payment.completed', created_at: '2026-12-18T07:53:04Z', actor_kind: 'regulator', review_level: null },
        { id: '2', action: 'workflow.step_completed', created_at: '2026-12-18T07:52:17Z', actor_kind: 'regulator', review_level: 2 },
        { id: '1', action: 'application.submitted', created_at: '2026-12-18T07:51:24Z', actor_kind: 'applicant', review_level: null },
      ],
      error: null,
    });
    renderTab();
    expect(await screen.findByText('Review level 2 approved')).toBeInTheDocument();
    expect(screen.getByText('Payment verified')).toBeInTheDocument();
    expect(screen.getByText('Application approved')).toBeInTheDocument();
    expect(screen.getByText('Application submitted')).toBeInTheDocument();
    expect(screen.getAllByText('Regulator')).toHaveLength(3);
    expect(rpc).toHaveBeenCalledWith('application_applicant_activity', { _application_id: 'app-1' });
    expect(from).not.toHaveBeenCalled();
  });

  it('reports a failed read instead of an empty history', async () => {
    rpc.mockResolvedValue({ data: null, error: { message: 'denied' } });
    renderTab();
    expect(await screen.findByRole('alert')).toHaveTextContent('Activity could not be loaded');
  });

  it('never describes internal-only actions', () => {
    expect(describeApplicantActivity({ action: 'workflow.action_taken', actor_kind: 'regulator', review_level: null })).toBeNull();
    expect(describeApplicantActivity({ action: 'workflow.reassigned', actor_kind: 'regulator', review_level: null })).toBeNull();
  });
});
