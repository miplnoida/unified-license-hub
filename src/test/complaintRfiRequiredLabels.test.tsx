import { describe, expect, it, vi } from 'vitest';
import { render, screen } from '@testing-library/react';
import { RaiseComplaintRfiDialog } from '@/components/complaints/RaiseComplaintRfiDialog';

vi.mock('@/components/auth/GuardedButton', () => ({
  GuardedButton: ({ children, module: _module, action: _action, ...props }: any) => <button {...props}>{children}</button>,
}));
vi.mock('@/hooks/useComplaintRfis', () => ({
  useRaiseComplaintRfi: () => ({ isPending: false, mutateAsync: vi.fn() }),
  useSubmitComplaintRfiForApproval: () => ({ isPending: false, mutateAsync: vi.fn() }),
  useComplaintRfiSettings: () => ({ data: { approval_required: true } }),
}));
vi.mock('@/hooks/useEmployeeApprovers', () => ({ useEmployeeApprovers: () => ({ data: [] }) }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
vi.mock('@/lib/notificationEvents', () => ({ dispatchNotificationEvent: vi.fn() }));

describe('complaint RFI required-field labels', () => {
  it('uses red asterisks for required questions and leaves optional fields unmarked', () => {
    render(
      <RaiseComplaintRfiDialog
        open
        onOpenChange={vi.fn()}
        complaintId="complaint-1"
        complaintNumber="CMP-2026-000001"
        licenseeId="entity-1"
      />,
    );

    const prompt = screen.getByLabelText('Information required *');
    expect(prompt).toBeRequired();
    expect((prompt as HTMLTextAreaElement).labels?.[0]?.querySelector('span')).toHaveClass('text-destructive');
    const responseType = screen.getByLabelText('Response type *');
    expect((responseType as HTMLButtonElement).labels?.[0]?.querySelector('span')).toHaveClass('text-destructive');
    expect(responseType).toHaveAttribute('aria-required', 'true');
    expect(screen.getByText('Covering summary')).not.toHaveTextContent('optional');
    expect(screen.getByText('Response due date')).not.toHaveTextContent('*');
    expect(screen.getByText('Nominated approver')).not.toHaveTextContent('optional');
  });
});
