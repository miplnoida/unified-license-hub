import { fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { SubmittedForms } from '@/components/applications/SubmittedForms';
import { toast } from 'sonner';

vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }));
vi.mock('@/hooks/useFormTemplates', () => ({
  useFormTemplate: () => ({ data: { name: 'Submitted application' } }),
  useLatestPublishedVersion: () => ({ data: { id: 'v1' } }),
  useFormVersion: () => ({ data: { id: 'v1' } }),
  useVersionSections: () => ({ data: [
    { id: 'first', title: 'Company details', sortOrder: 0, isRepeatable: false, fields: [
      { id: 'name', fieldName: 'name', label: 'Full name', type: 'text', required: true },
      { id: 'email', fieldName: 'email', label: 'Email', type: 'email', required: true },
      { id: 'address', fieldName: 'address', label: 'Address', type: 'text', required: true },
      { id: 'staff', fieldName: 'staff', label: 'Staff', type: 'table', required: true,
        tableColumns: [{ id: 'full_name', label: 'Full name', type: 'text' }] },
    ] },
    { id: 'last', title: 'Declarations', sortOrder: 1, isRepeatable: false, fields: [] },
  ] }),
}));

function mount(editable = false) {
  const save = vi.fn();
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(<QueryClientProvider client={client}><SubmittedForms
    formTemplateIds={['application']} formVersionIds={{ application: 'v1' }}
    formsData={{ application: { name: '++++', email: 'not-an-email', staff: [{ full_name: '123' }] } }}
    editable={editable} onSave={save} /> </QueryClientProvider>);
  return save;
}

describe('applicant Submitted Forms View navigation', () => {
  it('skips every field check and never saves while viewing invalid or incomplete stored answers', () => {
    vi.mocked(toast.error).mockClear();
    const save = mount();
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.getByRole('heading', { name: 'Declarations' })).toBeVisible();
    fireEvent.click(screen.getByRole('button', { name: 'Previous' }));
    expect(screen.getByRole('heading', { name: 'Company details' })).toBeVisible();
    expect(toast.error).not.toHaveBeenCalled();
    expect(save).not.toHaveBeenCalled();
    expect(screen.queryByRole('button', { name: 'Save Draft' })).toBeNull();
    expect(screen.queryByRole('textbox')).toBeNull();
  });

  it('still blocks Next with invalid answers in an explicit applicant editing journey', () => {
    vi.mocked(toast.error).mockClear();
    mount(true);
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.getByRole('heading', { name: 'Company details' })).toBeVisible();
    expect(toast.error).toHaveBeenCalledWith(
      'Please complete or correct the highlighted fields before continuing.', { id: 'form-next-validation' },
    );
  });
});