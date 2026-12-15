import { fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';
import { tableAnswerIssues } from '@/lib/tableAnswers';

vi.mock('sonner', () => ({ toast: Object.assign(vi.fn(), { error: vi.fn(), success: vi.fn(), info: vi.fn(), warning: vi.fn() }) }));
vi.mock('sweetalert2', () => ({ default: { fire: vi.fn() } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));

const columns = [
  { id: 'loc', label: 'Location', type: 'text' },
  { id: 'addr', label: 'Address', type: 'text' },
  { id: 'date', label: 'Planned opening date', type: 'date' },
];
const label = 'Branch / service point details';
const MESSAGE = 'Planned opening date is required. Enter a date as yyyy-mm-dd.';

function mount(rows: unknown[], required = true) {
  const onSubmit = vi.fn();
  const sections = [{ id: 's', title: 'Branches', sortOrder: 0, isRepeatable: false, fields: [{ id: 'b', fieldName: 'branches', label, type: 'table', required, tableColumns: columns }] }];
  render(<QueryClientProvider client={new QueryClient({ defaultOptions: { queries: { retry: false } } })}>
    <FormRenderer previewMode formName="Application" sections={sections as never} initialData={{ branches: rows }} onSaveDraft={() => {}} onSubmit={onSubmit} />
  </QueryClientProvider>);
  return onSubmit;
}

describe('date cells in a mandatory table', () => {
  it('flags only the blank date of a started row', () => {
    expect(tableAnswerIssues(label, [{ loc: 'Castries', addr: 'Bridge Street', date: '' }, { loc: 'Soufrière', addr: 'Church Street', date: '2027-03-01' }], columns, true))
      .toEqual([{ row: 0, columnId: 'date', label: `${label} → Planned opening date`, message: MESSAGE }]);
  });
  it('does not require other blank cells or dates in an optional table', () => {
    expect(tableAnswerIssues(label, [{ loc: 'Castries', addr: '', date: '2027-03-01' }], columns, true)).toEqual([]);
    expect(tableAnswerIssues(label, [{ loc: 'Castries', addr: 'Bridge Street', date: '' }], columns, false)).toEqual([]);
  });
  it('blocks Submit, marks the date cell and column, then submits once a yyyy-mm-dd date is entered', () => {
    const submit = mount([{ loc: 'Castries', addr: 'Bridge Street', date: '' }]);
    expect(screen.getByRole('columnheader', { name: /Planned opening date/ })).toHaveTextContent('*');
    expect(screen.getByRole('columnheader', { name: /Location/ })).not.toHaveTextContent('*');
    fireEvent.click(screen.getByRole('button', { name: /^Submit$/ }));
    expect(submit).not.toHaveBeenCalled();
    expect(screen.getByText(MESSAGE)).toBeVisible();
    const cell = screen.getByLabelText('Planned opening date (row 1)');
    expect(cell).toHaveAttribute('aria-invalid', 'true');
    expect(screen.getByLabelText('Location (row 1)')).toHaveAttribute('aria-invalid', 'false');
    fireEvent.change(cell, { target: { value: '2027-03-01' } });
    expect(screen.queryByText(MESSAGE)).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: /^Submit$/ }));
    expect(submit).toHaveBeenCalledTimes(1);
    expect(submit.mock.calls[0][0].branches[0].date).toBe('2027-03-01');
  });
});
