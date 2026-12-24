import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { MemoryRouter } from 'react-router-dom';
import { ApplicationCaseHeader } from '@/components/applications/ApplicationCaseHeader';
import type { ApplicationCaseModel } from '@/hooks/useApplicationCaseModels';

const state = vi.hoisted(() => ({ allowed: true, save: vi.fn(), success: vi.fn(), error: vi.fn(), officersFailed: false }));
vi.mock('@/components/auth/PermissionGate', () => ({ PermissionGate: ({ children, module, action }: any) => state.allowed && module === 'application_management' && action === 'edit' ? children : null }));
vi.mock('@/hooks/useApplicationCaseModels', () => ({ useApplicationCase: () => ({ data: null }) }));
vi.mock('@/hooks/useEmployeeApprovers', () => ({ useEmployeeApprovers: () => ({
  data: [{ id: 'officer-1', full_name: 'Licensing Officer', status: 'active' }, { id: 'inactive', full_name: 'Inactive Officer', status: 'inactive' }], isPending: false, isError: state.officersFailed,
}) }));
vi.mock('@/lib/applicationGovernedOps', () => ({ applicationTriageUpdate: (...args: any[]) => state.save(...args) }));
vi.mock('sonner', () => ({ toast: { success: (...args: any[]) => state.success(...args), error: (...args: any[]) => state.error(...args) } }));
vi.mock('@/components/ui/select', () => ({
  Select: ({ value, onValueChange, disabled, children }: any) => <select aria-label="Reviewing officer" value={value} onChange={e => onValueChange(e.target.value)} disabled={disabled}>{children}</select>,
  SelectTrigger: () => null, SelectValue: () => null, SelectContent: ({ children }: any) => <>{children}</>,
  SelectItem: ({ value, children }: any) => <option value={value}>{children}</option>,
}));

function setup(status = 'draft', audience: 'internal' | 'external' = 'internal') {
  const qc = new QueryClient({ defaultOptions: { queries: { retry: false }, mutations: { retry: false } } });
  const invalidate = vi.spyOn(qc, 'invalidateQueries');
  const model = { reference: 'APP-1', status, status_label: status, stage_label: status, applicant_name: 'Company', owner_user_id: null } as ApplicationCaseModel;
  render(<QueryClientProvider client={qc}><MemoryRouter><ApplicationCaseHeader applicationId="app-1" audience={audience} caseModel={model} /></MemoryRouter></QueryClientProvider>);
  return { invalidate };
}
function choose() {
  fireEvent.click(screen.getByRole('button', { name: 'Assign reviewing officer' }));
  fireEvent.change(screen.getByRole('combobox', { name: 'Reviewing officer' }), { target: { value: 'officer-1' } });
  fireEvent.click(screen.getByRole('button', { name: 'Save assignment' }));
}
beforeEach(() => { vi.clearAllMocks(); state.allowed = true; state.officersFailed = false; state.save.mockResolvedValue({ success: true, updated: 1 }); });
afterEach(cleanup);

describe('Reviewing-officer assignment on application detail', () => {
  it.each(['draft', 'in_progress', 'submitted', 'under_review'])('allows an authorised officer to assign a %s request without editing its answers or workflow', async status => {
    const { invalidate } = setup(status); choose();
    await waitFor(() => expect(state.success).toHaveBeenCalledWith('Reviewing officer updated'));
    expect(state.save).toHaveBeenCalledWith({ applicationIds: ['app-1'], assignedTo: 'officer-1' });
    for (const key of ['application-case', 'application-work-queue', 'application-work-queue-counts', 'supervisory-work-queue']) expect(invalidate).toHaveBeenCalledWith({ queryKey: [key] });
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });
  it('does not offer regulator assignment to the Primary User even with application edit rights', () => {
    setup('in_progress', 'external'); expect(screen.queryByRole('button', { name: 'Assign reviewing officer' })).not.toBeInTheDocument();
  });
  it('does not offer assignment to staff without application management edit authority', () => {
    state.allowed = false; setup(); expect(screen.queryByRole('button', { name: 'Assign reviewing officer' })).not.toBeInTheDocument();
  });
  it('does not report an unchanged or inaccessible record as a successful assignment', async () => {
    state.save.mockResolvedValue({ success: true, updated: 0 }); setup(); choose();
    await waitFor(() => expect(state.error).toHaveBeenCalled()); expect(state.success).not.toHaveBeenCalled(); expect(screen.getByRole('dialog')).toBeInTheDocument();
  });
  it('keeps a refused assignment open and displays its failure', async () => {
    state.save.mockRejectedValue(new Error('Application management authority required')); setup(); choose();
    await waitFor(() => expect(state.error).toHaveBeenCalledWith('Application management authority required')); expect(state.success).not.toHaveBeenCalled(); expect(screen.getByRole('dialog')).toBeInTheDocument();
  });
  it('blocks saving when the staff list failed to load', () => {
    state.officersFailed = true; setup(); fireEvent.click(screen.getByRole('button', { name: 'Assign reviewing officer' }));
    expect(screen.getByRole('alert')).toHaveTextContent('Staff officers could not be loaded'); expect(screen.getByRole('button', { name: 'Save assignment' })).toBeDisabled();
  });
});
