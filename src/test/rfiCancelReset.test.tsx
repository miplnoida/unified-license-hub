import { describe, expect, it, vi } from 'vitest';
import { fireEvent, render, screen } from '@testing-library/react';
import { RaiseRfiDialog } from '@/components/applications/RaiseRfiDialog';
import { RaiseComplaintRfiDialog } from '@/components/complaints/RaiseComplaintRfiDialog';
import { FilingLifecyclePanel } from '@/components/returns/FilingLifecyclePanel';

vi.mock('@/components/auth/GuardedButton', () => ({
  GuardedButton: ({ children, module: _module, action: _action, ...props }: any) => <button {...props}>{children}</button>,
}));
vi.mock('@/lib/applicationLifecycleGovernedOps', () => ({ applicationRfiRaise: vi.fn() }));
vi.mock('@/hooks/useRfiAutoSuggestions', () => ({ useRfiAutoSuggestions: () => ({ data: [], isLoading: false }) }));
vi.mock('@/hooks/useAuditLog', () => ({ logAction: vi.fn() }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { from: vi.fn() } }));
vi.mock('@/hooks/useComplaintRfis', () => ({
  useRaiseComplaintRfi: () => ({ isPending: false, mutateAsync: vi.fn() }),
  useSubmitComplaintRfiForApproval: () => ({ isPending: false, mutateAsync: vi.fn() }),
  useComplaintRfiSettings: () => ({ data: { approval_required: true } }),
}));
vi.mock('@/hooks/useEmployeeApprovers', () => ({ useEmployeeApprovers: () => ({ data: [] }) }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
vi.mock('@/lib/notificationEvents', () => ({ dispatchNotificationEvent: vi.fn() }));
vi.mock('@/hooks/useReturnsGovernance', () => ({
  useFilingExtensions: () => ({ data: [], isLoading: false }),
  useFilingEvidence: () => ({ data: [], isLoading: false }),
  useReturnsGovernanceMutations: () => ({
    raiseRfi: { isPending: false, mutateAsync: vi.fn() },
    requestAmendment: { mutateAsync: vi.fn() },
    decideAmendment: { mutateAsync: vi.fn() },
    requestExtension: { mutateAsync: vi.fn() },
    decideExtension: { mutateAsync: vi.fn() },
    attachEvidence: { mutateAsync: vi.fn() },
    withdrawEvidence: { mutateAsync: vi.fn() },
  }),
}));

describe('RFI Cancel resets unsaved entries', () => {
  it('clears the application RFI draft without closing the dialog', () => {
    const onOpenChange = vi.fn();
    render(
      <RaiseRfiDialog applicationId="app" raisedBy="officer" open onOpenChange={onOpenChange} />,
    );

    fireEvent.change(screen.getByLabelText('Summary'), { target: { value: 'Additional records are needed' } });
    fireEvent.change(screen.getByLabelText('Overall due date'), { target: { value: '2026-12-31' } });
    fireEvent.change(screen.getByLabelText('Information required *'), { target: { value: 'Provide the revised ownership record' } });
    fireEvent.change(screen.getByLabelText('Item due date'), { target: { value: '2026-12-30' } });
    fireEvent.click(screen.getByRole('button', { name: 'Add item' }));
    expect(screen.getByText('Items (2)')).toBeVisible();

    fireEvent.click(screen.getByRole('button', { name: 'Cancel' }));
    expect(onOpenChange).not.toHaveBeenCalled();
    expect(screen.getByRole('heading', { name: 'Request additional information' })).toBeVisible();

    expect(screen.getByLabelText('Summary')).toHaveValue('');
    expect(screen.getByLabelText('Overall due date')).toHaveValue('');
    expect(screen.getByLabelText('Information required *')).toHaveValue('');
    expect(screen.getByLabelText('Item due date')).toHaveValue('');
    expect(screen.getByText('Items (1)')).toBeVisible();
  });

  it('clears the complaint RFI draft without closing the dialog', () => {
    const onOpenChange = vi.fn();
    render(
      <RaiseComplaintRfiDialog
        open
        onOpenChange={onOpenChange}
        complaintId="complaint-1"
        complaintNumber="CMP-2026-000001"
        licenseeId="entity-1"
      />,
    );

    fireEvent.change(screen.getByLabelText('Covering summary'), { target: { value: 'Clarify the complaint response' } });
    fireEvent.change(document.querySelector('input[type="date"]') as HTMLInputElement, { target: { value: '2026-12-31' } });
    fireEvent.change(screen.getByLabelText('Information required *'), { target: { value: 'Provide the investigation chronology' } });
    fireEvent.click(screen.getByRole('button', { name: 'Add question' }));
    expect(screen.getByLabelText('Information required *', { selector: '#complaint-rfi-question-1' })).toBeVisible();

    fireEvent.click(screen.getByRole('button', { name: 'Cancel' }));
    expect(onOpenChange).not.toHaveBeenCalled();
    expect(screen.getByRole('heading', { name: 'Raise information request — CMP-2026-000001' })).toBeVisible();

    expect(screen.getByLabelText('Covering summary')).toHaveValue('');
    expect(document.querySelector('input[type="date"]')).toHaveValue('');
    expect(screen.getByLabelText('Information required *')).toHaveValue('');
    expect(screen.queryByLabelText('Information required *', { selector: '#complaint-rfi-question-1' })).toBeNull();
  });

  it('clears the return RFI message without closing the dialog', () => {
    render(
      <FilingLifecyclePanel
        audience="REGULATOR"
        filingId="filing-1"
        versionId="version-1"
        periodId="period-1"
      />,
    );

    fireEvent.click(screen.getByRole('button', { name: 'Raise information request' }));
    fireEvent.change(screen.getByLabelText('Information required'), { target: { value: 'Explain the reported variance in detail' } });
    fireEvent.click(screen.getByRole('button', { name: 'Cancel' }));

    expect(screen.getByRole('heading', { name: 'Raise an information request' })).toBeVisible();
    expect(screen.getByLabelText('Information required')).toHaveValue('');
  });
});
