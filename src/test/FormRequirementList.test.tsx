import { describe, expect, it } from 'vitest';
import { render, screen } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { FormRequirementList } from '@/components/applications/FormRequirementList';
import type { FormRequirementDetail } from '@/lib/licensingReadiness';

const draft: FormRequirementDetail = {
  requirement_id: 'r1',
  template_id: 'tpl-1',
  form_name: 'Money Service Business License Application',
  form_version_label: '2.0',
  is_required: true,
  requirement_status: 'PENDING',
  outstanding: true,
  blocking: true,
  diagnosis: 'DRAFT_INCOMPLETE',
  reason: 'Saved as a draft with 2 mandatory item(s) still missing. The form has not been submitted.',
  response: { status: 'draft', source: 'application_draft' },
  field_evaluation: 'EVALUATED',
  missing_items: [
    { section_id: 'sec-kyc', section_title: 'KYC Procedures', field_name: 'retention', label: 'Record Retention Policy', kind: 'field' },
    { section_id: 'sec-kyc', section_title: 'KYC Procedures', field_name: 'kyc_doc', label: 'KYC Procedures Document', kind: 'document' },
  ],
  not_evaluated: [],
};

const linked: FormRequirementDetail = {
  ...draft,
  requirement_id: 'r2',
  template_id: 'tpl-2',
  form_name: 'QA-B1 Form',
  outstanding: false,
  blocking: false,
  diagnosis: 'CLEAR',
  reason: 'Submitted and linked to this requirement.',
  missing_items: [],
};

function renderList(props: Partial<React.ComponentProps<typeof FormRequirementList>> = {}) {
  return render(
    <MemoryRouter>
      <FormRequirementList applicationId="app-1" requirements={[draft, linked]} {...props} />
    </MemoryRouter>,
  );
}

describe('FormRequirementList', () => {
  it('shows the form name, the server reason, the section and each missing item', () => {
    renderList();
    expect(screen.getByText('Money Service Business License Application')).toBeInTheDocument();
    expect(screen.getByText('Incomplete')).toBeInTheDocument();
    expect(screen.getByText(draft.reason!)).toBeInTheDocument();
    expect(screen.getByText('KYC Procedures')).toBeInTheDocument();
    expect(screen.getByText('Record Retention Policy')).toBeInTheDocument();
    expect(screen.getByText('KYC Procedures Document')).toBeInTheDocument();
    expect(screen.getByText('Submitted')).toBeInTheDocument();
  });

  it('links to the affected form and section', () => {
    renderList();
    expect(screen.getByRole('link', { name: 'Go to section' })).toHaveAttribute(
      'href', '/applications/app-1?tab=form&form=tpl-1&section=sec-kyc');
    expect(screen.getByRole('link', { name: 'Open form' })).toHaveAttribute(
      'href', '/applications/app-1?tab=form&form=tpl-1&section=sec-kyc');
  });

  it('offers no form link when the applicant cannot edit', () => {
    renderList({ allowFormLinks: false });
    expect(screen.queryByRole('link')).toBeNull();
    expect(screen.getByText('Record Retention Policy')).toBeInTheDocument();
  });

  it('offers the configuration link only to staff who manage forms', () => {
    const config: FormRequirementDetail = { ...draft, requirement_id: 'r3', diagnosis: 'CONFIGURATION_MISSING', missing_items: [], reason: 'The pinned form version has no field definitions, so it cannot be completed. Regulator configuration is required.' };
    const { unmount } = render(<MemoryRouter><FormRequirementList applicationId="app-1" requirements={[config]} /></MemoryRouter>);
    expect(screen.queryByRole('link')).toBeNull();
    unmount();
    render(<MemoryRouter><FormRequirementList applicationId="app-1" requirements={[config]} canManageForms /></MemoryRouter>);
    expect(screen.getByRole('link', { name: 'Open form configuration' })).toHaveAttribute('href', '/admin/forms/tpl-1/view');
  });
});
