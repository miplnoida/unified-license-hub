import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';

const fire = vi.fn();
vi.mock('sweetalert2', () => ({ default: { fire: (...a: unknown[]) => fire(...a) } }));
vi.mock('sonner', () => ({ toast: Object.assign(vi.fn(), { error: vi.fn(), success: vi.fn(), info: vi.fn(), warning: vi.fn() }) }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));

function renderTable() {
  const qc = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  const fields = [{
    id: 't', fieldName: 'branches', label: 'Branch / service point details', type: 'table', required: true,
    tableColumns: [{ id: 'name', label: 'Branch name', type: 'text' }],
  }];
  render(
    <QueryClientProvider client={qc}>
      <FormRenderer formName="QA" sections={[{ id: 's1', title: 'Details', sortOrder: 0, isRepeatable: false, fields }] as unknown as Parameters<typeof FormRenderer>[0]['sections']}
        initialData={{ branches: [{ name: 'Castries' }, { name: 'Vieux Fort' }] }} onSaveDraft={() => {}} onSubmit={() => {}} />
    </QueryClientProvider>,
  );
}

beforeEach(() => fire.mockReset());

describe('deleting a table row asks first', () => {
  it('keeps the row when the applicant cancels', async () => {
    fire.mockResolvedValue({ isConfirmed: false });
    renderTable();
    fireEvent.click(screen.getByRole('button', { name: 'Delete row 2' }));
    await waitFor(() => expect(fire).toHaveBeenCalledTimes(1));
    expect(screen.getByDisplayValue('Vieux Fort')).toBeInTheDocument();
  });

  it('removes the row only after the applicant confirms', async () => {
    fire.mockResolvedValue({ isConfirmed: true });
    renderTable();
    fireEvent.click(screen.getByRole('button', { name: 'Delete row 2' }));
    await waitFor(() => expect(screen.queryByDisplayValue('Vieux Fort')).toBeNull());
    expect(screen.getByDisplayValue('Castries')).toBeInTheDocument();
  });
});
