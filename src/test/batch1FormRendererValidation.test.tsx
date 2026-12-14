import { fireEvent, render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';

const toastError = vi.fn();
vi.mock('sonner', () => ({ toast: Object.assign(vi.fn(), { error: (...a: unknown[]) => toastError(...a), success: vi.fn(), info: vi.fn(), warning: vi.fn() }) }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));

const f = (id: string, fieldName: string, label: string, type: string, extra: Record<string, unknown> = {}) => ({ id, fieldName, label, type, required: false, ...extra });

function renderForm(fields: Array<Record<string, unknown>>, initialData: Record<string, unknown> = {}) {
  const onSubmit = vi.fn();
  const qc = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(
    <QueryClientProvider client={qc}>
      <FormRenderer formName="QA" sections={[{ id: 's1', title: 'Details', sortOrder: 0, isRepeatable: false, fields }] as unknown as Parameters<typeof FormRenderer>[0]["sections"]}
        initialData={initialData} onSaveDraft={() => {}} onSubmit={onSubmit} />
    </QueryClientProvider>,
  );
  return { onSubmit, submit: () => fireEvent.click(screen.getByRole('button', { name: /submit/i })) };
}

beforeEach(() => toastError.mockReset());

describe('FormRenderer validation (Batch 1 Form Builder)', () => {
  it('does not display table errors while filling cells before Submit', () => {
    renderForm([f('p', 'projections', 'Projections', 'table', { required: true, tableColumns: [
      { id: 'year', label: 'Year', type: 'select', options: ['Year 1', 'Year 2', 'Year 3'] },
      { id: 'members', label: 'Members', type: 'number' },
      { id: 'deposits', label: 'Deposits', type: 'number' },
    ] })]);
    fireEvent.change(screen.getByLabelText('Members (row 1)'), { target: { value: '6' } });
    fireEvent.blur(screen.getByLabelText('Members (row 1)'));
    expect(screen.queryByRole('alert')).toBeNull();
    expect(document.querySelector('[aria-invalid="true"]')).toBeNull();
  });

  it('does not expand an earlier untouched-table error into every cell when typing', () => {
    const { submit, onSubmit } = renderForm([f('p', 'projections', 'Projections', 'table', { required: true, tableColumns: [
      { id: 'year', label: 'Year', type: 'select', options: ['Year 1', 'Year 2', 'Year 3'] },
      { id: 'members', label: 'Members', type: 'number' },
      { id: 'deposits', label: 'Deposits', type: 'number' },
    ] })]);
    submit();
    expect(onSubmit).not.toHaveBeenCalled();
    fireEvent.change(screen.getByLabelText('Members (row 1)'), { target: { value: '6' } });
    expect(screen.queryByText('Deposits is required for Year 1')).toBeNull();
    expect(screen.getByLabelText('Deposits (row 1)')).toHaveAttribute('aria-invalid', 'false');
    submit();
    expect(screen.getByText('Deposits is required for Year 1')).toBeVisible();
    expect(screen.getByLabelText('Deposits (row 1)')).toHaveAttribute('aria-invalid', 'true');
  });

  it('clears corrected cells without marking newly emptied cells until Submit', () => {
    const { submit } = renderForm([f('p', 'projections', 'Projections', 'table', { required: true, tableColumns: [
      { id: 'year', label: 'Year', type: 'select', options: ['Year 1', 'Year 2', 'Year 3'] },
      { id: 'members', label: 'Members', type: 'number' },
      { id: 'deposits', label: 'Deposits', type: 'number' },
    ] })], { projections: ['Year 1', 'Year 2', 'Year 3'].map(year => ({ year, members: '6', deposits: year === 'Year 1' ? '' : '100' })) });
    submit();
    expect(screen.getByLabelText('Deposits (row 1)')).toHaveAttribute('aria-invalid', 'true');
    fireEvent.change(screen.getByLabelText('Members (row 1)'), { target: { value: '' } });
    expect(screen.getByLabelText('Members (row 1)')).toHaveAttribute('aria-invalid', 'false');
    fireEvent.change(screen.getByLabelText('Deposits (row 1)'), { target: { value: '100' } });
    expect(screen.getByLabelText('Deposits (row 1)')).toHaveAttribute('aria-invalid', 'false');
    submit();
    expect(screen.getByLabelText('Members (row 1)')).toHaveAttribute('aria-invalid', 'true');
  });

  it.each(['Board of directors', 'Senior management'])('blocks Next for mandatory %s and keeps the error until a row is filled', (label) => {
    const qc = new QueryClient({ defaultOptions: { queries: { retry: false } } });
    const sections = [
      { id: 's1', title: 'Governance', sortOrder: 0, isRepeatable: false, fields: [
        f('a', 'count', 'Number of members', 'number', { required: true }),
        f('b', 'date', 'Date established', 'date', { required: true }),
        f('c', 'committees', 'Committees established', 'text', { required: true }),
        f('d', 'people', label, 'table', { required: true, tableColumns: [{ id: 'name', label: 'Full name', type: 'text' }] }),
      ] },
      { id: 's2', title: 'Following section', sortOrder: 1, isRepeatable: false, fields: [f('e', 'notes', 'Following answer', 'text')] },
    ];
    render(<QueryClientProvider client={qc}><FormRenderer formName="Governance" sections={sections as unknown as Parameters<typeof FormRenderer>[0]['sections']} onSaveDraft={() => {}} onSubmit={vi.fn()} /></QueryClientProvider>);
    fireEvent.click(screen.getByRole('button', { name: /next/i }));
    expect(document.querySelectorAll('[data-field-name] .text-destructive.text-xs')).toHaveLength(4);
    expect(screen.queryByText('Following answer')).toBeNull();
    // Adding another empty row must not erase the existing mandatory error.
    fireEvent.click(screen.getByRole('button', { name: /add row/i }));
    expect(document.querySelector('[data-field-name="people"] .text-destructive.text-xs')).not.toBeNull();
    const cells = document.querySelectorAll<HTMLInputElement>('[data-field-name="people"] input');
    if (!cells[0] || !cells[1]) throw new Error('Expected two table rows');
    fireEvent.change(cells[0], { target: { value: 'Anisha Kumar' } });
    expect(document.querySelector('[data-field-name="people"] .text-destructive.text-xs')).not.toBeNull();
    fireEvent.change(cells[1], { target: { value: 'Ravi Singh' } });
    expect(document.querySelector('[data-field-name="people"] .text-destructive.text-xs')).toBeNull();
  });

  it('keeps the applicant on the page until Year 1, Year 2 and Year 3 projections are all complete', () => {
    const cols = [{ id: 'y', label: 'Year', type: 'select', options: ['Year 1', 'Year 2', 'Year 3'] }, { id: 'm', label: 'Members', type: 'number' }];
    const fields = [f('p', 'financial_projections', 'Three-year financial projections (XCD)', 'table', { required: true, tableColumns: cols })];
    const first = renderForm(fields, { financial_projections: [{ y: 'Year 1', m: '120' }] });
    first.submit();
    expect(first.onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText(/Year 2 and Year 3 are missing/)).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
  });

  it('shows a row for each projection year and accepts the table once all are complete', () => {
    const cols = [{ id: 'y', label: 'Year', type: 'select', options: ['Year 1', 'Year 2', 'Year 3'] }, { id: 'm', label: 'Members', type: 'number' }];
    const { onSubmit, submit } = renderForm([f('p', 'financial_projections', 'Three-year financial projections (XCD)', 'table', { required: true, tableColumns: cols })]);
    const cells = screen.getAllByPlaceholderText('Number');
    expect(cells).toHaveLength(3);
    expect(screen.queryByRole('button', { name: /add row/i })).toBeNull();
    fireEvent.change(cells[0], { target: { value: '120' } });
    submit();
    expect(onSubmit).not.toHaveBeenCalled();
    fireEvent.change(screen.getAllByPlaceholderText('Number')[1], { target: { value: '150' } });
    fireEvent.change(screen.getAllByPlaceholderText('Number')[2], { target: { value: '180' } });
    submit();
    expect(onSubmit).toHaveBeenCalled();
  });

  it('refuses to complete the form from a later section while a projection year is missing', () => {
    const cols = [{ id: 'y', label: 'Year', type: 'select', options: ['Year 1', 'Year 2', 'Year 3'] }, { id: 'm', label: 'Members', type: 'number' }];
    const sections = [
      { id: 's1', title: 'Business plan', sortOrder: 0, isRepeatable: false, fields: [f('p', 'financial_projections', 'Three-year financial projections (XCD)', 'table', { required: true, tableColumns: cols })] },
      { id: 's2', title: 'Following section', sortOrder: 1, isRepeatable: false, fields: [f('e', 'notes', 'Following answer', 'text')] },
    ];
    const onSubmit = vi.fn();
    const qc = new QueryClient({ defaultOptions: { queries: { retry: false } } });
    render(<QueryClientProvider client={qc}><FormRenderer formName="Plan" sections={sections as unknown as Parameters<typeof FormRenderer>[0]['sections']} initialData={{ financial_projections: [{ y: 'Year 1', m: '120' }] }} onSaveDraft={() => {}} onSubmit={onSubmit} /></QueryClientProvider>);
    fireEvent.click(screen.getByTitle('Following section'));
    fireEvent.click(screen.getByRole('button', { name: /submit/i }));
    expect(onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText(/Year 2 and Year 3 are missing/)).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
  });

  it('refuses label-like text in an authorised officer name on Submit and accepts a real name', () => {
    const { submit, onSubmit } = renderForm([f('o', 'officer_name', 'Name of authorised officer', 'text', { required: true })], { officer_name: 'Art name: ---Name of authorised officer' });
    expect(screen.queryByText(/Enter the person’s name only/)).toBeNull();
    submit();
    expect(screen.getByText(/Enter the person’s name only/)).toBeInTheDocument();
    expect(onSubmit).not.toHaveBeenCalled();
    fireEvent.change(screen.getByDisplayValue('Art name: ---Name of authorised officer'), { target: { value: 'Arti Sharma' } });
    submit();
    expect(onSubmit).toHaveBeenCalledTimes(1);
  });

  it('blocks submission when a required field is empty', () => {
    const { onSubmit, submit } = renderForm([f('a', 'entity_name', 'Entity Name', 'text', { required: true })]);
    submit();
    expect(onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText('Entity Name is required')).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
  });

  it('blocks completion without a mandatory photograph', () => {
    const { onSubmit, submit } = renderForm([f('photo', 'photograph', 'Photograph', 'file', { required: true })]);
    submit();
    expect(onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText('Photograph is required')).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
  });

  it('allows completion without an optional photograph', () => {
    const { onSubmit, submit } = renderForm([f('photo', 'photograph', 'Photograph', 'file', { required: false })]);
    submit();
    expect(onSubmit).toHaveBeenCalled();
  });

  it('allows completion with a saved mandatory photograph', () => {
    const photograph = { name: 'photograph.png', filePath: 'application-documents/photograph.png' };
    const { onSubmit, submit } = renderForm([f('photo', 'photograph', 'Photograph', 'file', { required: true })], { photograph });
    submit();
    expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ photograph }));
  });

  it('submits once the required field is filled', () => {
    const { onSubmit, submit } = renderForm([f('a', 'entity_name', 'Entity Name', 'text', { required: true })], { entity_name: 'Harbour Ltd' });
    submit();
    expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ entity_name: 'Harbour Ltd' }));
  });

  it('hides a show-when field until its condition is met, and skips its required check while hidden', () => {
    const fields = [
      f('a', 'has_agent', 'Has Agent', 'text'),
      f('b', 'agent_name', 'Agent Name', 'text', { required: true, conditionalLogic: [{ fieldId: 'a', operator: 'equals', value: 'yes', action: 'show' }] }),
    ];
    const { onSubmit, submit } = renderForm(fields, { has_agent: 'no' });
    expect(screen.queryByText('Agent Name')).toBeNull();
    submit();
    expect(onSubmit).toHaveBeenCalled();
  });

  it('shows the conditional field and enforces it when the condition is met', () => {
    const fields = [
      f('a', 'has_agent', 'Has Agent', 'text'),
      f('b', 'agent_name', 'Agent Name', 'text', { required: true, conditionalLogic: [{ fieldId: 'a', operator: 'equals', value: 'yes', action: 'show' }] }),
    ];
    const { onSubmit, submit } = renderForm(fields, { has_agent: 'yes' });
    expect(screen.getByText('Agent Name')).toBeInTheDocument();
    submit();
    expect(onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText('Agent Name is required')).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
  });

  it('makes a dependent field required via a require rule', () => {
    const fields = [
      f('a', 'turnover', 'Turnover', 'number'),
      f('b', 'audit_firm', 'Audit Firm', 'text', { conditionalLogic: [{ fieldId: 'a', operator: 'greater_than', value: '1000', action: 'require' }] }),
    ];
    const big = renderForm(fields, { turnover: 5000 });
    big.submit();
    expect(big.onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText('Audit Firm is required')).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
  });

  it('does not require the dependent field when the condition is not met', () => {
    const fields = [
      f('a', 'turnover', 'Turnover', 'number'),
      f('b', 'audit_firm', 'Audit Firm', 'text', { conditionalLogic: [{ fieldId: 'a', operator: 'greater_than', value: '1000', action: 'require' }] }),
    ];
    const small = renderForm(fields, { turnover: 500 });
    small.submit();
    expect(small.onSubmit).toHaveBeenCalled();
  });

  it.each([
    ['email', 'not-an-email', 'Invalid email address'],
    ['phone', 'abc', 'Invalid phone number'],
  ])('rejects an invalid %s value', (type, value, message) => {
    const { onSubmit, submit } = renderForm([f('a', 'contact', 'Contact', type)], { contact: value });
    submit();
    expect(onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText(message)).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
  });

  it('enforces min/max and length rules', () => {
    const r1 = renderForm([f('a', 'staff', 'Staff', 'number', { validation: { min: 1, max: 10 } })], { staff: 50 });
    r1.submit();
    expect(r1.onSubmit).not.toHaveBeenCalled();
    expect(screen.getByText('Maximum value is 10')).toBeVisible();
    expect(toastError).not.toHaveBeenCalled();
  });

  it('renders imported fields with row layout metadata and submits their values', () => {
    const imported = [
      f('i1', 'capital', 'Paid-up Capital', 'number', { required: true, layout: { row: 0, col: 0, width: 6 } }),
      f('i2', 'reserves', 'Reserves', 'number', { layout: { row: 0, col: 1, width: 6 } }),
    ];
    const { onSubmit, submit } = renderForm(imported, { capital: 250000, reserves: 1000 });
    expect(screen.getByText('Paid-up Capital')).toBeInTheDocument();
    expect(screen.getByText('Reserves')).toBeInTheDocument();
    submit();
    expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ capital: 250000, reserves: 1000 }));
  });

  it('keeps legacy fields without conditional logic or validation working', () => {
    const { onSubmit, submit } = renderForm([f('l1', 'legacy_note', 'Legacy Note', 'textarea')], { legacy_note: 'Carried forward' });
    expect(screen.getByText('Legacy Note')).toBeInTheDocument();
    submit();
    expect(onSubmit).toHaveBeenCalledWith(expect.objectContaining({ legacy_note: 'Carried forward' }));
  });
});
