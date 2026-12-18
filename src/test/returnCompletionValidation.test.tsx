import { act, fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';

vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }));

const sections = [
  { id: 'a', title: 'Reporting Details', sortOrder: 0, isRepeatable: false, fields: [
    { id: 'p', fieldName: 'project_name', label: 'Project name', type: 'text', required: true },
    { id: 'c', fieldName: 'has_complaints', label: 'Complaints received', type: 'text', required: false },
  ] },
  { id: 'b', title: 'Financial Position', sortOrder: 1, isRepeatable: false, fields: [
    { id: 't', fieldName: 'total_assets', label: 'Total assets', type: 'number', required: true },
    { id: 'd', fieldName: 'complaint_details', label: 'Complaint details', type: 'text', required: true,
      conditionalLogic: [{ fieldId: 'c', operator: 'equals', value: 'Yes', action: 'show' }] },
  ] },
] as Parameters<typeof FormRenderer>[0]['sections'];

function mount(initialData: Record<string, unknown>) {
  let validator: (() => boolean) | null = null;
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(<QueryClientProvider client={client}>
    <FormRenderer formName="" sections={sections} initialData={initialData} hideActions
      onCompletionValidator={(v) => { validator = v; }} onSaveDraft={vi.fn()} onSubmit={vi.fn()} />
  </QueryClientProvider>);
  const run = () => { let ok = false; act(() => { ok = validator!(); }); return ok; };
  return { run };
}

describe('return form completion', () => {
  it('refuses completion when a mandatory field is blank and shows it inline', () => {
    const { run } = mount({});
    expect(run()).toBe(false);
    expect(screen.getByText('Project name is required')).toBeVisible();
  });

  it('opens a later section whose mandatory field is blank', () => {
    const { run } = mount({ project_name: 'Lookout Ridge Residences' });
    expect(run()).toBe(false);
    expect(screen.getByText('Total assets is required')).toBeVisible();
  });

  it('accepts a complete form and ignores a hidden conditional mandatory field', () => {
    const { run } = mount({ project_name: 'Lookout Ridge Residences', total_assets: 9843000 });
    expect(run()).toBe(true);
  });

  it('counts a conditional mandatory field once it is shown', () => {
    const { run } = mount({ project_name: 'Lookout Ridge Residences', total_assets: 9843000, has_complaints: 'Yes' });
    expect(run()).toBe(false);
    expect(screen.getByText('Complaint details is required')).toBeVisible();
  });
});
