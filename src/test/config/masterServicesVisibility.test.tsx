import { render, screen } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { describe, expect, it, vi } from 'vitest';

const { services } = vi.hoisted(() => ({ services: vi.fn(() => ({ data: [], isLoading: false, error: null })) }));
vi.mock('@/hooks/useMasterConfig', () => ({
  useSectors: () => ({ data: [] }),
  useSubSectors: () => ({ data: [] }),
  useCategories: () => ({ data: [] }),
  useServices: services,
  useMasterMutations: () => ({}),
}));
vi.mock('@/contexts/RegulatorContext', () => ({ useRegulator: () => ({ activeRegulatorId: 'other-regulator' }) }));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => <>{children}</> }));
vi.mock('@/components/layout/WorkingRegulatorBar', () => ({ WorkingRegulatorBar: () => null }));
vi.mock('@/components/shared/DataTableShell', () => ({ DataTableShell: () => null }));
vi.mock('@/components/admin/MasterDataImportDialog', () => ({ MasterDataImportDialog: () => null, downloadSampleExcel: vi.fn() }));
vi.mock('@/components/auth/GuardedButton', () => ({ GuardedButton: () => null }));
vi.mock('@/hooks/useCan', () => ({ useCan: () => true }));
vi.mock('@/hooks/use-toast', () => ({ useToast: () => ({ toast: vi.fn() }) }));

import MasterConfiguration from '@/pages/admin/MasterConfiguration';

describe('Master Services visibility', () => {
  it('requests all caller-readable services regardless of the remembered regulator', () => {
    render(<MemoryRouter initialEntries={['/admin/masters/services']}><MasterConfiguration /></MemoryRouter>);
    expect(screen.getByRole('tab', { name: 'Services' })).toBeInTheDocument();
    expect(services).toHaveBeenCalledWith();
  });
});