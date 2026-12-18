/* eslint-disable @typescript-eslint/no-explicit-any -- loose mocks for page-level tests */
/**
 * Batch 1 closure — Form Builder save/import authorization (current rule:
 * form_management.edit is required to save or import; create alone cannot).
 */
import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor, act } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';

const state = vi.hoisted(() => ({
  perms: [] as string[],
  save: vi.fn(),
  importProps: null as any,
  editing: false,
  sectorQuery: vi.fn(),
  subSectorQuery: vi.fn(),
  categoryQuery: vi.fn(),
  serviceQuery: vi.fn(),
}));

vi.mock('@/hooks/useCan', () => ({ useCan: (m: string, a: string) => state.perms.includes(`${m}.${a}`) }));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => <div>{children}</div> }));
vi.mock('@/contexts/RegulatorContext', () => ({ useRegulator: () => ({ activeRegulatorId: 'r1' }) }));
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }));
const q = { data: [], isLoading: false, isFetched: true };
vi.mock('@/hooks/useMasterConfig', () => ({
  useSectors: (...args: unknown[]) => {
    state.sectorQuery(...args);
    return { ...q, data: [
      { id: 'sector-1', name: 'Banking', status: 'active', regulator_id: 'r1' },
      { id: 'sector-2', name: 'Real Estate', status: 'active', regulator_id: null },
      { id: 'sector-3', name: 'AI Investment', status: 'active', regulator_id: 'r2' },
      { id: 'sector-4', name: 'Retired Sector', status: 'inactive', regulator_id: 'r1' },
    ] };
  },
  useSubSectors: (...args: unknown[]) => {
    state.subSectorQuery(...args);
    return { ...q, data: [
      { id: 'sub-1', name: 'Commercial banking', sector_id: 'sector-1', status: 'active' },
      { id: 'sub-2', name: 'Property Developers', sector_id: 'sector-2', status: 'active' },
    ] };
  },
  useCategories: (...args: unknown[]) => {
    state.categoryQuery(...args);
    return { ...q, data: [
      { id: 'category-1', name: 'Bank licence', sub_sector_id: 'sub-1', status: 'active' },
      { id: 'category-2', name: 'Residential', sub_sector_id: 'sub-2', status: 'active' },
    ] };
  },
  useServices: (...args: unknown[]) => { state.serviceQuery(...args); return q; },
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
import { supabase } from '@/integrations/supabase/client';

// Keep authorization/empty-field cases independent of taxonomy: successful
// saves below must now supply the selections required by the owner.
async function selectTaxonomy() {
  fireEvent.keyDown(screen.getByRole('combobox', { name: /^Sector/ }), { key: 'ArrowDown' });
  fireEvent.click(await screen.findByRole('option', { name: 'Banking' }));
  fireEvent.keyDown(screen.getByRole('combobox', { name: /^Sub-Sector/ }), { key: 'ArrowDown' });
  fireEvent.click(await screen.findByRole('option', { name: 'Commercial banking' }));
  fireEvent.keyDown(screen.getByRole('combobox', { name: /^Category/ }), { key: 'ArrowDown' });
  fireEvent.click(await screen.findByRole('option', { name: 'Bank licence' }));
}

const open = () => render(<MemoryRouter initialEntries={[state.editing ? '/admin/forms/create?type=pre_license&id=form-1' : '/admin/form-builder']}><FormBuilder /></MemoryRouter>);
const saveBtn = () => screen.getByRole('button', { name: /save form/i });

beforeEach(() => {
  vi.clearAllMocks();
  // jsdom does not implement scrolling; Radix Select focuses and scrolls the
  // selected item in the real browser.
  HTMLElement.prototype.scrollIntoView = vi.fn();
  state.perms = []; state.save = vi.fn().mockResolvedValue({}); state.importProps = null; state.editing = false;
});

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
    await selectTaxonomy();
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

describe('Form Builder sector visibility', () => {
  beforeEach(() => { state.perms = ['form_management.edit']; });

  it('offers every active readable sector and its children on create, without a regulator filter', async () => {
    open();
    fireEvent.keyDown(screen.getByRole('combobox', { name: /^Sector/ }), { key: 'ArrowDown' });
    expect(await screen.findByRole('option', { name: 'Banking' })).toBeVisible();
    expect(screen.getByRole('option', { name: 'AI Investment' })).toBeVisible();
    expect(screen.getByRole('option', { name: 'Real Estate' })).toBeVisible();
    expect(screen.queryByRole('option', { name: 'Retired Sector' })).not.toBeInTheDocument();

    fireEvent.click(screen.getByRole('option', { name: 'Real Estate' }));
    fireEvent.keyDown(screen.getByRole('combobox', { name: /^Sub-Sector/ }), { key: 'ArrowDown' });
    fireEvent.click(await screen.findByRole('option', { name: 'Property Developers' }));
    fireEvent.keyDown(screen.getByRole('combobox', { name: /^Category/ }), { key: 'ArrowDown' });
    expect(await screen.findByRole('option', { name: 'Residential' })).toBeVisible();

    for (const query of [state.sectorQuery, state.subSectorQuery, state.categoryQuery, state.serviceQuery]) {
      expect(query).toHaveBeenCalled();
      for (const args of query.mock.calls) expect(args).toEqual([]);
    }
  });

  it('keeps sectors from other regulators and unassigned sectors available on edit', async () => {
    state.editing = true;
    open();
    expect(await screen.findByDisplayValue('Existing form')).toBeVisible();
    fireEvent.keyDown(screen.getByRole('combobox', { name: /^Sector/ }), { key: 'ArrowDown' });
    expect(await screen.findByRole('option', { name: 'Banking' })).toBeVisible();
    expect(screen.getByRole('option', { name: 'AI Investment' })).toBeVisible();
    expect(screen.getByRole('option', { name: 'Real Estate' })).toBeVisible();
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
    await selectTaxonomy();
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

describe('Form Builder required taxonomy feedback', () => {
  beforeEach(() => { state.perms = ['form_management.edit']; });

  it.each(['pre_license', 'post_license', 'returns', 'internal_license_action', 'internal', 'fit_and_proper'])('prevents name-only %s creation', type => {
    render(<MemoryRouter initialEntries={[`/admin/forms/create?type=${type}`]}><FormBuilder /></MemoryRouter>);
    fireEvent.change(screen.getByRole('textbox', { name: /Form Name/ }), { target: { value: 'Licence application' } });
    fireEvent.click(screen.getByText('Text Input'));
    fireEvent.click(saveBtn());
    expect(screen.getByText('Please select a sector.')).toBeInTheDocument();
    expect(screen.getByText('Please select a sub-sector.')).toBeInTheDocument();
    expect(screen.getByText('Please select a category.')).toBeInTheDocument();
    expect(state.save).not.toHaveBeenCalled();
    expect(supabase.from).not.toHaveBeenCalled();
  });

  it('shows all missing selections even when no fields have been added', () => {
    open();
    fireEvent.change(screen.getByRole('textbox', { name: /Form Name/ }), { target: { value: 'Licence application' } });
    fireEvent.click(saveBtn());
    expect(screen.getByText('Please select a sector.')).toBeInTheDocument();
    expect(screen.getByText('Please select a sub-sector.')).toBeInTheDocument();
    expect(screen.getByText('Please select a category.')).toBeInTheDocument();
    expect(screen.getByRole('alert')).toHaveTextContent('Please add at least one field');
    expect(screen.getByRole('combobox', { name: /^Sector/ })).toHaveFocus();
    expect(state.save).not.toHaveBeenCalled();
    expect(supabase.from).not.toHaveBeenCalled();
  });

  it('prevents a multi-sheet import from creating any records without selections', async () => {
    render(<MemoryRouter initialEntries={['/admin/forms/create?type=returns']}><FormBuilder /></MemoryRouter>);
    await act(async () => {
      await state.importProps.onMultiSheetImport({ fileName: 'Annual return.xlsx', sheets: [], allCrossSheetRefs: [] });
    });
    expect(screen.getByText('Please select a sector.')).toBeInTheDocument();
    expect(supabase.from).not.toHaveBeenCalled();
  });

  it('blocks name-only saves and clears each inline error after selection', async () => {
    open();
    fireEvent.change(screen.getByRole('textbox', { name: /Form Name/ }), { target: { value: 'Licence application' } });
    fireEvent.click(screen.getByText('Text Input'));
    fireEvent.click(saveBtn());
    expect(screen.getByText('Please select a sector.')).toBeInTheDocument();
    expect(screen.getByText('Please select a sub-sector.')).toBeInTheDocument();
    expect(screen.getByText('Please select a category.')).toBeInTheDocument();
    expect(screen.getByRole('combobox', { name: /^Sector/ })).toHaveFocus();
    expect(state.save).not.toHaveBeenCalled();
    await selectTaxonomy();
    expect(screen.queryByText('Please select a sector.')).not.toBeInTheDocument();
    expect(screen.queryByText('Please select a sub-sector.')).not.toBeInTheDocument();
    expect(screen.queryByText('Please select a category.')).not.toBeInTheDocument();
    fireEvent.click(saveBtn());
    await waitFor(() => expect(state.save).toHaveBeenCalledTimes(1));
    expect(state.save.mock.calls[0][0].template).toMatchObject({ sector_id: 'sector-1', sub_sector_id: 'sub-1', category_id: 'category-1' });
  });
});
