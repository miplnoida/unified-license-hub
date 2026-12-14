import { fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';

const toastError = vi.fn();
vi.mock('sonner', () => ({ toast: Object.assign(vi.fn(), { error: (...a: unknown[]) => toastError(...a), success: vi.fn(), info: vi.fn(), warning: vi.fn() }) }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));

describe('Form preview runs validation (D4)', () => {
  it('blocks preview submit while a required field is empty and passes once filled', () => {
    const onSubmit = vi.fn();
    const qc = new QueryClient();
    render(
      <QueryClientProvider client={qc}>
        <FormRenderer previewMode formName="Preview" onSaveDraft={() => {}} onSubmit={onSubmit}
          sections={[{ id: 's1', title: 'Details', sortOrder: 0, isRepeatable: false,
            fields: [{ id: 'a', fieldName: 'entity_name', label: 'Entity Name', type: 'text', required: true }] }] as never} />
      </QueryClientProvider>,
    );
    fireEvent.click(screen.getByRole('button', { name: /submit/i }));
    expect(onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText('Entity Name is required')).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
    fireEvent.change(screen.getByRole('textbox'), { target: { value: 'Harbour Ltd' } });
    fireEvent.click(screen.getByRole('button', { name: /submit/i }));
    expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ entity_name: 'Harbour Ltd' }));
  });
});
