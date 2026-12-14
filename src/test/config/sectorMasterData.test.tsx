import { fireEvent, render, screen, within, waitFor } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { beforeEach, describe, expect, it, vi } from 'vitest';

const state = vi.hoisted(() => ({
  editable: true, error: null as Error | null, loading: false,
  sectors: [{ id: 'sector-1', name: 'Credit Unions', status: 'active', regulator_id: 'regulator-1' }],
  subSectors: [{ id: 'sub-1', sector_id: 'sector-1', name: 'Community Credit Unions', sector_name: 'Credit Unions', status: 'active' }],
  categories: [{ id: 'category-1', sector_id: 'sector-1', sub_sector_id: 'sub-1', name: 'Deposit Taking', sector_name: 'Credit Unions', sub_sector_name: 'Community Credit Unions', status: 'active' }],
  sectorRead: vi.fn(), subRead: vi.fn(), categoryRead: vi.fn(), serviceRead: vi.fn(),
  sectorSave: vi.fn(async () => ({})), subSave: vi.fn(async () => ({})), categorySave: vi.fn(async () => ({})), toast: vi.fn(),
}));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => <>{children}</> }));
vi.mock('@/components/layout/WorkingRegulatorBar', () => ({ WorkingRegulatorBar: () => <p>Working Regulator: Financial Services</p> }));
vi.mock('@/contexts/RegulatorContext', () => ({ useRegulator: () => ({ activeRegulatorId: 'regulator-1' }) }));
vi.mock('@/hooks/useCan', () => ({ useCan: () => state.editable }));
vi.mock('@/hooks/usePermissions', () => ({ useUserDynamicPermissions: () => ({ hasPermission: () => state.editable, isLoading: false, isAssignmentOnly: false }) }));
vi.mock('@/hooks/use-toast', () => ({ useToast: () => ({ toast: state.toast }) }));
vi.mock('@/hooks/useMasterConfig', () => {
  const result = (data: any) => ({ data, error: state.error, isLoading: state.loading, refetch: vi.fn() });
  return {
    useSectors: (...args: any[]) => { state.sectorRead(...args); return result(state.sectors); },
    useSubSectors: (...args: any[]) => { state.subRead(...args); return result(state.subSectors); },
    useCategories: (...args: any[]) => { state.categoryRead(...args); return result(state.categories); },
    useServices: (...args: any[]) => { state.serviceRead(...args); return result([]); },
    useMasterMutations: () => ({ upsertSector: { mutateAsync: state.sectorSave }, upsertSubSector: { mutateAsync: state.subSave }, upsertCategory: { mutateAsync: state.categorySave } }),
  };
});
vi.mock('@/components/admin/MasterDataImportDialog', () => ({
  downloadSampleExcel: vi.fn(),
  MasterDataImportDialog: ({ open, onImport }: any) => open ? <button onClick={() => onImport([{ name: 'Cooperative Finance', status: 'active', rowNumber: 2 }])}>Import checked rows</button> : null,
}));
import MasterConfiguration from '@/pages/admin/MasterConfiguration';
const open = (tab = 'sectors') => render(<MemoryRouter initialEntries={[`/admin/masters/${tab}`]}><MasterConfiguration /></MemoryRouter>);
beforeEach(() => { vi.clearAllMocks(); state.editable = true; state.error = null; state.loading = false; });
describe('Master taxonomy independent of regulator', () => {
  it('reads all three master lists without regulator filter but preserves Services scope', () => {
    open();
    expect(state.sectorRead).toHaveBeenCalledWith(); expect(state.subRead).toHaveBeenCalledWith(); expect(state.categoryRead).toHaveBeenCalledWith();
    expect(state.serviceRead).toHaveBeenCalledWith('regulator-1');
  });
  it('creates an unassigned sector despite a selected working regulator', async () => {
    open(); fireEvent.click(screen.getByRole('button', { name: 'Add Sector' }));
    fireEvent.change(screen.getByPlaceholderText('Enter sector name...'), { target: { value: 'Cooperative Finance' } });
    fireEvent.click(screen.getByRole('button', { name: 'Create' }));
    await waitFor(() => expect(state.sectorSave).toHaveBeenCalledWith({ id: undefined, name: 'Cooperative Finance', status: 'active', regulator_id: null }));
  });
  it('omits ownership on ordinary edits of an associated sector', async () => {
    open(); fireEvent.click(screen.getByRole('button', { name: 'Edit' }));
    fireEvent.change(screen.getByPlaceholderText('Enter sector name...'), { target: { value: 'Credit Union Institutions' } });
    fireEvent.click(screen.getByRole('button', { name: 'Update' }));
    await waitFor(() => expect(state.sectorSave).toHaveBeenCalledWith({ id: 'sector-1', name: 'Credit Union Institutions', status: 'active' }));
  });
  it('imports sectors without the working regulator', async () => {
    open(); fireEvent.click(screen.getByRole('button', { name: 'Import Excel' }));
    fireEvent.click(screen.getByRole('button', { name: 'Import checked rows' }));
    await waitFor(() => expect(state.sectorSave).toHaveBeenCalledWith({ name: 'Cooperative Finance', status: 'active', regulator_id: null }));
  });
  it('still rejects globally duplicate sector names', () => {
    open(); fireEvent.click(screen.getByRole('button', { name: 'Add Sector' }));
    fireEvent.change(screen.getByPlaceholderText('Enter sector name...'), { target: { value: 'credit unions' } });
    fireEvent.click(screen.getByRole('button', { name: 'Create' }));
    expect(state.sectorSave).not.toHaveBeenCalled(); expect(state.toast).toHaveBeenCalledWith(expect.objectContaining({ title: 'Duplicate Entry' }));
  });
  it.each(['sub-sectors', 'categories'])('still requires parent selections for %s', async tab => {
    open(tab); fireEvent.click(screen.getByRole('button', { name: tab === 'categories' ? 'Add Category' : 'Add Sub-Sector' }));
    fireEvent.change(within(screen.getByRole('dialog')).getByRole('textbox'), { target: { value: 'Community Finance' } });
    fireEvent.click(screen.getByRole('button', { name: 'Create' }));
    expect(state.subSave).not.toHaveBeenCalled(); expect(state.categorySave).not.toHaveBeenCalled();
    expect(state.toast).toHaveBeenCalledWith(expect.objectContaining({ title: tab === 'categories' ? 'Sector & Sub-Sector are required' : 'Sector is required' }));
  });
  it('does not allow read-only users to create or edit master records', () => {
    state.editable = false; open();
    expect(screen.queryByRole('button', { name: 'Add Sector' })).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Edit' })).not.toBeInTheDocument();
  });
});
