import { describe, it, expect, vi } from 'vitest';
import { render, screen } from '@testing-library/react';

const STORED = {
  id: 'pay-1', application_id: 'app-1', amount: 150, status: 'pending_verification', currency: 'XCD',
  payment_method: 'offline', transaction_ref: '47885899969', payment_channel: 'offline',
  offline_method: 'bank_transfer', verification_status: 'pending', bank_name: 'SBI', finance_status: 'pending',
};

vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    rpc: vi.fn(),
    functions: { invoke: vi.fn() },
    from: () => ({
      select: () => ({ eq: () => ({ maybeSingle: () => Promise.resolve({ data: STORED, error: null }) }) }),
    }),
  },
}));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: { id: 'staff-1' } }) }));
vi.mock('@/components/payments/PaymentAttachments', () => ({ PaymentAttachments: () => null }));
vi.mock('@/components/payments/PaymentRemarksThread', () => ({ PaymentRemarksThread: () => null }));
vi.mock('@/lib/applicationFeeBreakdown', () => ({ resolveApplicationFeeBreakdown: () => Promise.resolve([]) }));

import { PaymentVerificationDialog } from '@/components/applications/PaymentVerificationDialog';

// What the applications list passes: a summary without the offline details.
const summary = { id: 'pay-1', amount: 150, status: 'pending_verification', currency: 'XCD', payment_method: 'offline' };

describe('Payment Details popup', () => {
  it('offers staff the verify controls even when opened from a list summary', async () => {
    render(<PaymentVerificationDialog open onOpenChange={() => {}} payment={summary} applicationNumber="APP-2026-002046" isAdminView />);
    expect(await screen.findByRole('button', { name: /Verify & issue invoice/ })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /Reject payment/ })).toBeInTheDocument();
    expect(screen.getByText('47885899969')).toBeInTheDocument();
    expect(screen.getByText(/Adding a remark does not verify it/)).toBeInTheDocument();
  });

  it('shows the payer a waiting notice and no verify control', async () => {
    render(<PaymentVerificationDialog open onOpenChange={() => {}} payment={summary} applicationNumber="APP-2026-002046" isAdminView={false} />);
    expect(await screen.findByText('47885899969')).toBeInTheDocument();
    expect(screen.getByText(/waiting for the Finance team to verify it/)).toBeInTheDocument();
    expect(screen.getAllByText('Awaiting Finance verification').length).toBeGreaterThan(0);
    expect(screen.queryByRole('button', { name: /Verify/ })).toBeNull();
    expect(screen.queryByText(/Review and verify payment/)).toBeNull();
  });
});
