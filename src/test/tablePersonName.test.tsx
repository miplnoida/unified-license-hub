import { fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';
import { personNameInputAllowed, PERSON_NAME_MESSAGE } from '@/lib/personName';
import { tableAnswerIssues } from '@/lib/tableAnswers';

vi.mock('sonner', () => ({ toast: Object.assign(vi.fn(), { error: vi.fn(), success: vi.fn(), info: vi.fn(), warning: vi.fn() }) }));
vi.mock('sweetalert2', () => ({ default: { fire: vi.fn() } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
const columns = [{ id: 'name', label: 'Full name', type: 'text' }, { id: 'title', label: 'Title', type: 'text' }];

function mount(name = '') {
  const submit = vi.fn();
  const sections = [{ id: 's', title: 'Officers', sortOrder: 0, isRepeatable: false, fields: [{ id: 'b', fieldName: 'board', label: 'Board of directors', type: 'table', required: true, tableColumns: columns }] }];
  render(<QueryClientProvider client={new QueryClient({ defaultOptions: { queries: { retry: false } } })}>
    <FormRenderer previewMode formName="Application" sections={sections as never} initialData={{ board: [{ name, title: 'Director' }] }} onSaveDraft={() => {}} onSubmit={submit} />
  </QueryClientProvider>);
  return submit;
}

describe('personal names in tables', () => {
  it('refuses signs and digits but preserves legitimate punctuation and unrelated fields', () => {
    for (const value of ['++++ -----', '-----', '+++', 'John+Smith', 'John123', '@John']) expect(personNameInputAllowed(columns[0], value)).toBe(false);
    for (const value of ['', 'Anne-Marie', "O'Neil", 'José St. Clair', '张伟', 'Mary ']) expect(personNameInputAllowed(columns[0], value)).toBe(true);
    expect(personNameInputAllowed(columns[1], '++++ -----')).toBe(true);
  });
  it('reports an existing symbols-only name on its exact cell even in an optional table', () => {
    expect(tableAnswerIssues('Senior management', [{ name: '++++ -----', title: 'Director' }], columns, false)).toEqual([
      { row: 0, columnId: 'name', label: 'Senior management → Full name', message: PERSON_NAME_MESSAGE },
    ]);
  });
  it('rejects invalid changes and accepts a genuine name without affecting Title', () => {
    const submit = mount();
    const input = screen.getByLabelText('Full name (row 1)');
    fireEvent.change(input, { target: { value: '++++ -----' } });
    expect(input).toHaveValue('');
    fireEvent.change(input, { target: { value: "Anne-Marie O'Neil" } });
    expect(input).toHaveValue("Anne-Marie O'Neil");
    fireEvent.click(screen.getByRole('button', { name: /^Submit$/ }));
    expect(submit).toHaveBeenCalledTimes(1);
    expect(submit.mock.calls[0][0].board[0]).toEqual({ name: "Anne-Marie O'Neil", title: 'Director' });
  });
  it('blocks an invalid saved name and clears only its error after correction', () => {
    const submit = mount('++++ -----');
    expect(screen.queryByText(PERSON_NAME_MESSAGE)).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: /^Submit$/ }));
    expect(submit).not.toHaveBeenCalled();
    expect(screen.getByText(PERSON_NAME_MESSAGE)).toBeVisible();
    expect(screen.getByLabelText('Full name (row 1)')).toHaveAttribute('aria-invalid', 'true');
    expect(screen.getByLabelText('Title (row 1)')).toHaveAttribute('aria-invalid', 'false');
    fireEvent.change(screen.getByLabelText('Full name (row 1)'), { target: { value: 'Marie Charles' } });
    expect(screen.queryByText(PERSON_NAME_MESSAGE)).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: /^Submit$/ }));
    expect(submit).toHaveBeenCalledTimes(1);
  });
});