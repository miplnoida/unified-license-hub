import { fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';
import { PERSON_NAME_MESSAGE } from '@/lib/personName';

vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }));

const sections = [
  { id: 'aml', title: 'Compliance & AML/CFT', sortOrder: 0, isRepeatable: false, fields: [
    { id: 'co', fieldName: 'compliance_officer_name', label: 'Compliance officer name', type: 'text', required: true },
    { id: 'mlro', fieldName: 'money_laundering_reporting_officer', label: 'Money laundering reporting officer (MLRO)', type: 'text', required: true },
  ] },
  { id: 'last', title: 'Declarations', sortOrder: 1, isRepeatable: false, fields: [] },
] as Parameters<typeof FormRenderer>[0]['sections'];

function mount(readOnly = false, readOnlyStyle?: 'answers' | 'inputs', singleSection = false) {
  const submit = vi.fn();
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  const ui = (view: boolean) => <QueryClientProvider client={client}>
    <FormRenderer formName="Application" sections={singleSection ? [sections[0]] : sections} initialData={{ compliance_officer_name: 'John 123', money_laundering_reporting_officer: '++++' }}
      readOnly={view} readOnlyStyle={readOnlyStyle} onSaveDraft={vi.fn()} onSubmit={submit} />
  </QueryClientProvider>;
  const result = render(ui(readOnly));
  return { ...result, submit, showReadOnly: () => result.rerender(ui(true)) };
}

const field = (container: HTMLElement, name: string) => container.querySelector(`[data-field-name="${name}"] input`)!;

describe('compliance officer and MLRO validation', () => {
  it('reports invalid names during applicant filling on blur and blocks Next until corrected', () => {
    const { container } = mount();
    fireEvent.blur(field(container, 'compliance_officer_name'));
    expect(screen.getByText(PERSON_NAME_MESSAGE)).toBeVisible();
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.getAllByText(PERSON_NAME_MESSAGE)).toHaveLength(2);
    expect(screen.getByRole('heading', { name: 'Compliance & AML/CFT' })).toBeVisible();
    fireEvent.change(field(container, 'compliance_officer_name'), { target: { value: 'Janelle Osborne' } });
    fireEvent.change(field(container, 'money_laundering_reporting_officer'), { target: { value: 'Mary Ryan' } });
    expect(screen.queryByText(PERSON_NAME_MESSAGE)).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.getByRole('heading', { name: 'Declarations' })).toBeVisible();
  });

  it('blocks applicant submission with invalid compliance and MLRO names', () => {
    const { submit } = mount(false, undefined, true);
    fireEvent.click(screen.getByRole('button', { name: /^Submit$/ }));
    expect(submit).not.toHaveBeenCalled();
    expect(screen.getAllByText(PERSON_NAME_MESSAGE)).toHaveLength(2);
  });

  for (const style of ['answers', 'inputs'] as const) {
    it(`does not validate or block approver navigation in ${style} mode`, () => {
      mount(true, style);
      fireEvent.click(screen.getByRole('button', { name: 'Next' }));
      expect(screen.getByRole('heading', { name: 'Declarations' })).toBeVisible();
      fireEvent.click(screen.getByRole('button', { name: 'Previous' }));
      expect(screen.queryByText(PERSON_NAME_MESSAGE)).toBeNull();
    });
  }

  it('hides existing applicant errors when switching to an approver view', () => {
    const { showReadOnly } = mount(false, 'inputs');
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.getAllByText(PERSON_NAME_MESSAGE)).toHaveLength(2);
    showReadOnly();
    expect(screen.queryByText(PERSON_NAME_MESSAGE)).toBeNull();
  });
});
