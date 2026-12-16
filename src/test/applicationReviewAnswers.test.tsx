import { render, screen, within } from '@testing-library/react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { ApplicationReviewBuilder } from '@/components/applications/ApplicationReviewBuilder';

const COUNTRY = '11111111-1111-4111-8111-111111111111';

const h = vi.hoisted(() => ({
  sections: [] as unknown[],
  load: { data: true, error: false },
  names: { names: {} as Record<string, string>, loading: false, failed: false },
}));

vi.mock('@/hooks/useFormTemplates', () => ({
  useLatestPublishedVersion: () => ({ data: { id: 'version-1' }, isLoading: false, isError: false }),
  useVersionSections: () => ({ data: h.load.data ? h.sections : undefined, isError: h.load.error }),
  useFormVersion: () => ({ data: null }),
}));
vi.mock('@/hooks/useMasterItemNames', () => ({ useMasterItemNames: () => h.names }));

const field = (id: string, type: string, label: string, extra: Record<string, unknown> = {}) =>
  ({ id, fieldName: id, type, label, required: false, ...extra });

const profile = {
  id: 'profile', title: 'Profile', sortOrder: 0, isRepeatable: false,
  fields: [
    field('branches', 'number', 'Number of branches'),
    field('has_parent', 'radio', 'Is there a parent company?', { options: ['Yes', 'No'] }),
    field('disqualified', 'checkbox', 'Any director disqualified'),
    field('country', 'select', 'Country of incorporation', { optionSource: 'master_data', masterDataTypeCode: 'COUNTRY' }),
    field('directors', 'table', 'Board of Directors', { tableColumns: [
      { id: 'name', label: 'Full Name', type: 'text' }, { id: 'term_ends', label: 'Term Ends', type: 'date' },
    ] }),
  ],
};
const signatories = {
  id: 'signatories', title: 'Authorised signatories', sortOrder: 1, isRepeatable: true,
  fields: [field('signatory_name', 'text', 'Signatory name'), field('limit', 'number', 'Signing limit')],
};

const data = {
  branches: 0, has_parent: 'No', country: COUNTRY,
  directors: [{ name: 'John Smith' }, {}, { name: 'David Jones', term_ends: '2016-05-03' }],
  __repeatable: { signatories: [{ signatory_name: 'Michael Brown', limit: 0 }, { signatory_name: 'Anna Charles', limit: '5000' }] },
};

const show = (formData: Record<string, unknown> = data) => render(
  <ApplicationReviewBuilder
    templates={[{ id: 'tpl', name: 'Credit Union Application' }]}
    formProgressMap={{ tpl: { data: formData } }}
    versionIdByTemplate={{ tpl: 'version-1' }}
    mode="readonly" policyConsent={false} onAcknowledge={() => {}}
  />,
);
const answer = (label: string) => screen.getByText(label, { selector: 'div' }).parentElement!.parentElement as HTMLElement;

beforeEach(() => {
  h.sections = [profile, signatories];
  h.load = { data: true, error: false };
  h.names = { names: { [COUNTRY]: 'Saint Lucia' }, loading: false, failed: false };
});

describe('Review & Submit answers', () => {
  it('saved-answer preview cannot ask for declaration or offer a forward action', () => {
    render(<ApplicationReviewBuilder
      templates={[{ id: 'tpl', name: 'Credit Union Application' }]}
      formProgressMap={{ tpl: { data } }}
      mode="readonly" previewOnly onAcknowledge={() => { throw new Error('Preview must never proceed'); }}
    />);
    expect(screen.getByText('John Smith')).toBeInTheDocument();
    expect(screen.queryByRole('checkbox')).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Confirm & Proceed' })).not.toBeInTheDocument();
  });
  it('shows zero, No, an unticked box and the list name instead of blanks or record ids', () => {
    show();
    expect(within(answer('Number of branches')).getByText('0')).toBeInTheDocument();
    expect(within(answer('Is there a parent company?')).getByText('No')).toBeInTheDocument();
    expect(within(answer('Any director disqualified')).getByText('No')).toBeInTheDocument();
    expect(within(answer('Country of incorporation')).getByText('Saint Lucia')).toBeInTheDocument();
    expect(screen.queryByText(COUNTRY)).toBeNull();
  });

  it('lists only the rows entered in a table, with a dash for an empty cell', () => {
    show();
    const rows = screen.getAllByRole('row').slice(1).map((r) => within(r).getAllByRole('cell').map((c) => c.textContent));
    expect(rows).toEqual([['John Smith', '—'], ['David Jones', '2016-05-03']]);
  });

  it('shows each entry of a repeating section', () => {
    show();
    expect(screen.getByText('Entry 1')).toBeInTheDocument();
    expect(screen.getByText('Entry 2')).toBeInTheDocument();
    expect(screen.getByText('Michael Brown')).toBeInTheDocument();
    expect(screen.getByText('Anna Charles')).toBeInTheDocument();
    expect(screen.getByText('5000')).toBeInTheDocument();
  });

  it('says the form is loading or unavailable instead of listing raw answers', () => {
    h.load = { data: false, error: false };
    const first = show();
    expect(screen.getByText('Loading this form…')).toBeInTheDocument();
    expect(screen.queryByText('John Smith')).toBeNull();
    first.unmount();
    h.load = { data: false, error: true };
    show();
    expect(screen.getByText(/This form could not be loaded/)).toBeInTheDocument();
    expect(screen.queryByText(/Branches/)).toBeNull();
  });
});
