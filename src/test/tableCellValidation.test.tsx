import { fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';
import { tableAnswerIssues } from '@/lib/tableAnswers';

const toastError = vi.fn();
vi.mock('sonner', () => ({ toast: Object.assign(vi.fn(), { error: (...a: unknown[]) => toastError(...a), success: vi.fn(), info: vi.fn(), warning: vi.fn() }) }));
vi.mock('sweetalert2', () => ({ default: { fire: vi.fn() } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
const columns = [
  { id: 'year', label: 'Year', type: 'select', options: ['Year 1', 'Year 2', 'Year 3'] },
  ...['Members', 'Total assets', 'Loans', 'Deposits', 'Net surplus'].map(label => ({ id: label, label, type: 'number' })),
];
const label = 'Three-year financial projections (XCD)';
const full = (year: string) => ({ year, Members: 500, 'Total assets': 2500000, Loans: 1200000, Deposits: 1800000, 'Net surplus': 7500 });
const incomplete = () => [full('Year 1'), full('Year 2'), { ...full('Year 3'), Deposits: '', 'Net surplus': '' }];
function mount(next = false) {
  const onSubmit = vi.fn();
  const sections = [{ id: 'business', title: 'Business Plan', sortOrder: 0, isRepeatable: false, fields: [{ id: 'p', fieldName: 'projections', label, type: 'table', required: true, tableColumns: columns }] }];
  if (next) sections.push({ id: 'finish', title: 'Finish', sortOrder: 1, isRepeatable: false, fields: [] });
  render(<QueryClientProvider client={new QueryClient({ defaultOptions: { queries: { retry: false } } })}>
    <FormRenderer previewMode formName="Application" sections={sections as never} initialData={{ projections: incomplete() }} onSaveDraft={() => {}} onSubmit={onSubmit} />
  </QueryClientProvider>);
  return onSubmit;
}
beforeEach(() => toastError.mockReset());
describe('required projection cells', () => {
  it('identifies the final two cells individually', () => {
    expect(tableAnswerIssues(label, incomplete(), columns, true)).toEqual([
      { row: 2, columnId: 'Deposits', label: `${label} → Deposits (Year 3)`, message: 'Deposits is required for Year 3' },
      { row: 2, columnId: 'Net surplus', label: `${label} → Net surplus (Year 3)`, message: 'Net surplus is required for Year 3' },
    ]);
  });
  it('reports missing cells in every row, including whitespace', () => {
    expect(tableAnswerIssues(label, [{ ...full('Year 1'), Members: '  ' }, full('Year 2'), ...incomplete().slice(2)], columns, true).map(e => e.columnId)).toEqual(['Members', 'Deposits', 'Net surplus']);
  });
  it('accepts zero values and complete rows without altering answers', () => {
    const rows = [full('Year 1'), full('Year 2'), { ...full('Year 3'), Deposits: 0, 'Net surplus': 0 }];
    const original = structuredClone(rows);
    expect(tableAnswerIssues(label, rows, columns, true)).toEqual([]);
    expect(rows).toEqual(original);
  });
  it('preserves missing-year guidance', () => {
    expect(tableAnswerIssues(label, [full('Year 1')], columns, true)[0]).toMatchObject({ row: null, message: expect.stringContaining('Year 2 and Year 3 are missing') });
  });
  it.each(['Next', 'Submit'])('%s keeps individual errors inline and only Next shows a common notice', action => {
    const submit = mount(action === 'Next');
    fireEvent.click(screen.getByRole('button', { name: new RegExp(`^${action}$`) }));
    expect(submit).not.toHaveBeenCalled();
    expect(screen.getByText('Deposits is required for Year 3')).toBeVisible();
    expect(screen.getByText('Net surplus is required for Year 3')).toBeVisible();
    expect(screen.getByLabelText('Deposits (row 3)')).toHaveAttribute('aria-invalid', 'true');
    expect(screen.getByLabelText('Net surplus (row 3)')).toHaveAttribute('aria-invalid', 'true');
    for (const name of ['Members', 'Total assets', 'Loans', 'Deposits', 'Net surplus']) {
      expect(screen.getByLabelText(`${name} (row 1)`)).toHaveAttribute('aria-invalid', 'false');
      expect(screen.getByLabelText(`${name} (row 2)`)).toHaveAttribute('aria-invalid', 'false');
    }
    for (const name of ['Members', 'Total assets', 'Loans']) {
      expect(screen.getByLabelText(`${name} (row 3)`)).toHaveAttribute('aria-invalid', 'false');
    }
    if (action === 'Next') {
      expect(toastError).toHaveBeenCalledExactlyOnceWith('Please complete or correct the highlighted fields before continuing.', { id: 'form-next-validation' });
    } else {
      expect(toastError).not.toHaveBeenCalled();
    }
  });
  it('clears only the corrected cell and submits once both are filled', () => {
    const submit = mount();
    fireEvent.click(screen.getByRole('button', { name: /^Submit$/ }));
    fireEvent.change(screen.getByLabelText('Deposits (row 3)'), { target: { value: '0' } });
    expect(screen.queryByText('Deposits is required for Year 3')).toBeNull();
    expect(screen.getByLabelText('Deposits (row 3)')).toHaveAttribute('aria-invalid', 'false');
    expect(screen.getByLabelText('Net surplus (row 3)')).toHaveAttribute('aria-invalid', 'true');
    expect(screen.getByText('Net surplus is required for Year 3')).toBeVisible();
    fireEvent.change(screen.getByLabelText('Net surplus (row 3)'), { target: { value: '10000' } });
    fireEvent.click(screen.getByRole('button', { name: /^Submit$/ }));
    expect(submit).toHaveBeenCalledTimes(1);
  });
  it('checks a skipped projection section on Submit', () => {
    const submit = mount(true);
    fireEvent.click(screen.getByRole('button', { name: /Finish/ }));
    fireEvent.click(screen.getByRole('button', { name: /^Submit$/ }));
    expect(submit).not.toHaveBeenCalled();
    expect(screen.getByText('Deposits is required for Year 3')).toBeVisible();
    expect(screen.getByText('Net surplus is required for Year 3')).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
  });
});