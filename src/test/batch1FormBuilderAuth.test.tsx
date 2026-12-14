/* eslint-disable @typescript-eslint/no-explicit-any -- loose mocks for page-level tests */
/**
 * Batch 1 closure — Form Builder save/import authorization (current rule:
 * form_management.edit is required to save or import; create alone cannot).
 */
import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';

const state = vi.hoisted(() => ({ perms: [] as string[], save: vi.fn(), importProps: null as any, editing: false }));

vi.mock('@/hooks/useCan', () => ({ useCan: (m: string, a: string) => state.perms.includes(`${m}.${a}`) }));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => <div>{children}</div> }));
vi.mock('@/contexts/RegulatorContext', () => ({ useRegulator: () => ({ activeRegulatorId: 'r1' }) }));
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }));
const q = { data: [], isLoading: false, isFetched: true };
vi.mock('@/hooks/useMasterConfig', () => ({
  useSectors: () => state.editing ? { ...q, data: [{ id: 'sector-1', name: 'Banking', status: 'active', regulator_id: 'r1' }] } : q,
  useSubSectors: () => q,
  useCategories: () => q,
  useServices: () => q,
}));
vi.mock('@/hooks/useReturnsManagement', () => ({ useReturnTypes: () => q }));
vi.mock('@/hooks/useFormTemplates', () => ({
  useFormTemplate: () => ({ data: state.editing ? { id: 'form-1', name: 'Existing form', form_type: 'pre_license', regulator_id: 'r1' } : null, isFetched: true }),
  useLatestVersion: () => ({ data: state.editing ? {
    id: 'version-1', template_id: 'form-1', version: 1, status: 'draft',
    schema_snapshot: [{ id: 'section-1', title: 'Details', sortOrder: 0, isRepeatable: false, fields: [{ id: 'field-1', type: 'text', label: 'Applicant name', fieldName: 'applicant_name', required: false }] }],
  } : null, isFetched: true }),
  useFormVersion: () => ({ data: null, isFetched: true }),
  useFormVersions: () => ({ data: [] }),
  useFormFields: () => ({ data: [], isFetched: true }),
  useFieldConditions: () => ({ data: [], isFetched: true }),
  useSaveFormTemplate: () => ({ mutateAsync: state.save }),
  fieldRowsToSections: () => [],
}));
vi.mock('@/components/form-builder/VersionHistory', () => ({ VersionHistory: () => null }));
vi.mock('@/components/form-builder/FileImport', () => ({
  FileImportDialog: (p: any) => { state.importProps = p; return <button>Import File</button>; },
}));
vi.mock('@/components/form-builder/SectionManager', () => ({
  SectionManager: ({ sections, onDeleteField }: any) => <div>
    {sections.map((s: any) => s.fields.map((f: any) => (
      <button key={f.id} onClick={() => onDeleteField(s.id, f.id)}>Remove last field</button>
    )))}
  </div>,
}));
vi.mock('@/components/form-builder/FieldProperties', () => ({ FormBuilderFieldProperties: () => null }));
vi.mock('@/components/form-renderer/FormRenderer', () => ({ FormRenderer: () => null }));
vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    from: vi.fn(() => ({ upsert: vi.fn().mockResolvedValue({ error: null }) })),
    rpc: vi.fn(),
  },
}));

import FormBuilder from '@/pages/admin/FormBuilder';

const open = () => render(<MemoryRouter initialEntries={[state.editing ? '/admin/forms/create?type=pre_license&id=form-1' : '/admin/form-builder']}><FormBuilder /></MemoryRouter>);
const saveBtn = () => screen.getByRole('button', { name: /save form/i });

beforeEach(() => { state.perms = []; state.save = vi.fn().mockResolvedValue({}); state.importProps = null; state.editing = false; });

describe('Form Builder save/import authorization', () => {
  it('edit permission: Save enabled and import offered as an edit action', () => {
    state.perms = ['form_management.view', 'form_management.edit'];
    open();
    expect(saveBtn()).not.toBeDisabled();
    expect(state.importProps?.writeAction).toBe('edit');
  });

  it('edit permission: Save runs the save mutation', async () => {
    state.perms = ['form_management.edit'];
    open();
    const name = screen.getAllByRole('textbox')[0];
    fireEvent.change(name, { target: { value: 'Annual Return' } });
    fireEvent.click(screen.getByText('Text Input'));
    fireEvent.click(saveBtn());
    await waitFor(() => expect(state.save).toHaveBeenCalledTimes(1));
  });

  it('create-only permission: cannot save or import (backend requires edit)', () => {
    state.perms = ['form_management.view', 'form_management.create'];
    open();
    expect(saveBtn()).toBeDisabled();
    fireEvent.click(saveBtn());
    expect(state.save).not.toHaveBeenCalled();
    expect(state.importProps).toBeNull();
  });

  it('view-only permission: cannot save or import', () => {
    state.perms = ['form_management.view'];
    open();
    expect(saveBtn()).toBeDisabled();
    expect(state.importProps).toBeNull();
    expect(state.save).not.toHaveBeenCalled();
  });
});

describe('Form Builder requires at least one field', () => {
  beforeEach(() => { state.perms = ['form_management.edit']; });

  it('blocks creating an empty form and shows the required message near the fields', async () => {
    open();
    fireEvent.click(saveBtn());
    expect(await screen.findByRole('alert')).toHaveTextContent('Please add at least one field before saving the form.');
    expect(state.save).not.toHaveBeenCalled();
  });

  it('clears the message after a field is added and allows saving', async () => {
    open();
    const name = screen.getAllByRole('textbox')[0];
    fireEvent.change(name, { target: { value: 'New applicant form' } });
    fireEvent.click(saveBtn());
    expect(await screen.findByRole('alert')).toBeInTheDocument();

    fireEvent.click(screen.getByText('Text Input'));
    await waitFor(() => expect(screen.queryByRole('alert')).not.toBeInTheDocument());
    fireEvent.click(saveBtn());
    await waitFor(() => expect(state.save).toHaveBeenCalledTimes(1));
  });

  it('blocks saving an existing form after its last field is removed', async () => {
    state.editing = true;
    open();
    fireEvent.click(await screen.findByRole('button', { name: 'Remove last field' }));
    fireEvent.click(saveBtn());

    expect(await screen.findByRole('alert')).toHaveTextContent('Please add at least one field before saving the form.');
    expect(state.save).not.toHaveBeenCalled();
  });
});
