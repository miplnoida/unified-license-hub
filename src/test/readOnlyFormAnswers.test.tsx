import { render, screen, within } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';

vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }));

const LONG = 'The credit union serves fishing and farming families across Gros Islet, Dennery and Micoud through three service points.';

const fields = [
  { id: 'f1', fieldName: 'institution_name', type: 'text', label: 'Institution name' },
  { id: 'f2', fieldName: 'branches', type: 'number', label: 'Number of branches' },
  { id: 'f3', fieldName: 'has_parent', type: 'radio', label: 'Is there a parent company?', options: ['Yes', 'No'] },
  { id: 'f4', fieldName: 'declaration', type: 'checkbox', label: 'Any director disqualified' },
  { id: 'f5', fieldName: 'established', type: 'date', label: 'Date established' },
  { id: 'f6', fieldName: 'profile', type: 'textarea', label: 'Institution profile' },
  { id: 'f7', fieldName: 'website', type: 'text', label: 'Website' },
  { id: 'f8', fieldName: 'directors', type: 'table', label: 'Board of Directors', tableColumns: [
    { id: 'name', label: 'Full Name', type: 'text' },
    { id: 'position', label: 'Position', type: 'text' },
    { id: 'appointed', label: 'Date Appointed', type: 'date' },
    { id: 'term_ends', label: 'Term Ends', type: 'date' },
  ] },
  { id: 'f9', fieldName: 'evidence', type: 'file', label: 'Board minutes', allowMultiple: true },
];

const directors: Array<Record<string, string>> = [
  { name: 'John Smith', position: 'Chairperson', appointed: '2010-07-02', status: 'Active' },
  { name: 'Michael Brown', position: 'Director of Member Services and Outreach', appointed: '2015-05-06', term_ends: '2020-08-07' },
  { name: 'David Jones', position: 'Vice-Chairperson', appointed: '2011-07-02', term_ends: '2016-05-03' },
  {},
];

const answers = (rows = directors) => ({
  institution_name: 'Rodney Bay Community Credit Union Ltd',
  branches: 0,
  has_parent: 'No',
  established: '2010-07-02',
  profile: LONG,
  directors: rows,
  evidence: [
    { name: 'minutes.docx', filePath: 'private/minutes.docx', size: 2048 },
    { name: 'plan.pdf', filePath: 'private/plan.pdf', size: 4096 },
  ],
});

const sections = [{ id: 's1', title: 'Credit Union Profile', fields, sortOrder: 0, isRepeatable: false }] as Parameters<typeof FormRenderer>[0]['sections'];

function view(initialData: Record<string, unknown>, readOnlyStyle?: 'answers' | 'inputs') {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  const ui = (data: Record<string, unknown>) => (
    <QueryClientProvider client={client}>
      <FormRenderer formName="Licence application" sections={sections} initialData={data} readOnly readOnlyStyle={readOnlyStyle}
        onSaveDraft={vi.fn()} onSubmit={vi.fn()} />
    </QueryClientProvider>
  );
  const result = render(ui(initialData));
  return { ...result, show: (data: Record<string, unknown>) => result.rerender(ui(data)) };
}

const answerOf = (container: HTMLElement, fieldName: string) =>
  container.querySelector(`[data-field-name="${fieldName}"]`) as HTMLElement;
const bodyRows = () => screen.getAllByRole('row').slice(1).map((row) => within(row).getAllByRole('cell').map((c) => c.textContent));

describe('read-only form answers', () => {
  it('shows answers as text, not as disabled entry controls', () => {
    const { container } = view(answers());
    expect(screen.queryByRole('textbox')).toBeNull();
    expect(screen.queryByRole('spinbutton')).toBeNull();
    expect(screen.queryByRole('checkbox')).toBeNull();
    expect(screen.queryByRole('radio')).toBeNull();
    expect(answerOf(container, 'institution_name')).toHaveTextContent('Rodney Bay Community Credit Union Ltd');
    expect(answerOf(container, 'established')).toHaveTextContent('2010-07-02');
    expect(answerOf(container, 'profile')).toHaveTextContent(LONG);
  });

  it('shows zero, No and an unticked box as the answers they are', () => {
    const { container } = view(answers());
    expect(within(answerOf(container, 'branches')).getByText('0')).toBeInTheDocument();
    expect(within(answerOf(container, 'has_parent')).getByText('No')).toBeInTheDocument();
    expect(within(answerOf(container, 'declaration')).getByText('No')).toBeInTheDocument();
    expect(within(answerOf(container, 'website')).getByText('Not provided')).toBeInTheDocument();
  });

  it('shows every entered table row under exactly the configured columns', () => {
    view(answers());
    expect(screen.getAllByRole('columnheader').map((h) => h.textContent)).toEqual(['Full Name', 'Position', 'Date Appointed', 'Term Ends']);
    expect(bodyRows()).toEqual([
      ['John Smith', 'Chairperson', '2010-07-02', '—'],
      ['Michael Brown', 'Director of Member Services and Outreach', '2015-05-06', '2020-08-07'],
      ['David Jones', 'Vice-Chairperson', '2011-07-02', '2016-05-03'],
    ]);
    expect(screen.queryByText('Active')).toBeNull();
  });

  it('reflects an edited row and leaves out a deleted one', () => {
    const { show } = view(answers());
    show(answers([{ ...directors[0], position: 'Treasurer' }, directors[2]]));
    expect(bodyRows()).toEqual([
      ['John Smith', 'Treasurer', '2010-07-02', '—'],
      ['David Jones', 'Vice-Chairperson', '2011-07-02', '2016-05-03'],
    ]);
    expect(screen.queryByText('Michael Brown')).toBeNull();
  });

  it('offers Preview and Download for a PDF, and Download only for a Word file', () => {
    view(answers());
    expect(screen.getByRole('button', { name: 'Preview plan.pdf' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Download plan.pdf' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Download minutes.docx' })).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Preview minutes.docx' })).toBeNull();
    expect(screen.getByText('Download to review this file.')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /^Remove / })).toBeNull();
  });

  it('keeps the entry controls where a screen shows the form design instead of answers', () => {
    view({}, 'inputs');
    expect(screen.getAllByRole('textbox').length).toBeGreaterThan(0);
  });
});
