import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';

const mocks = vi.hoisted(() => ({ confirm: vi.fn(), deleteFile: vi.fn() }));
vi.mock('sweetalert2', () => ({ default: { fire: mocks.confirm } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }));
vi.mock('@/lib/formFileUpload', async original => ({
  ...await original<typeof import('@/lib/formFileUpload')>(), deleteFormFile: mocks.deleteFile,
}));

function renderFiles(mode: 'single' | 'multiple' | 'table', readOnly = false) {
  const onChange = vi.fn();
  const file = { name: 'minutes.docx', filePath: 'private/minutes.docx', versionId: 'old-version', groupId: 'group-1', size: 100 };
  const field = mode === 'table'
    ? { id: 'f1', fieldName: 'evidence', type: 'table', label: 'Branch documents', tableColumns: [
      { id: 'branch', label: 'Branch', type: 'text' }, { id: 'document', label: 'Document', type: 'file' },
    ] }
    : { id: 'f1', fieldName: 'evidence', type: 'file', label: 'Board minutes', allowMultiple: mode === 'multiple' };
  const evidence = mode === 'single' ? file : mode === 'multiple'
    ? [file, { ...file, name: 'capital.xlsx', groupId: 'group-2' }]
    : [{ branch: 'Castries', document: file }];
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(<QueryClientProvider client={client}><FormRenderer formName="Governance"
    sections={[{ id: 's1', title: 'Documents', fields: [field], sortOrder: 0, isRepeatable: false }] as Parameters<typeof FormRenderer>[0]['sections']}
    initialData={{ evidence }} readOnly={readOnly} onChange={onChange} onSaveDraft={vi.fn()} onSubmit={vi.fn()} />
  </QueryClientProvider>);
  return onChange;
}

beforeEach(() => { vi.clearAllMocks(); mocks.confirm.mockResolvedValue({ isConfirmed: true }); });

describe('form file removal preserves saved versions', () => {
  it.each(['single', 'multiple', 'table'] as const)('keeps the %s attachment on Cancel', async mode => {
    mocks.confirm.mockResolvedValue({ isConfirmed: false });
    const onChange = renderFiles(mode);
    fireEvent.click(screen.getByRole('button', { name: 'Remove minutes.docx' }));
    await waitFor(() => expect(mocks.confirm).toHaveBeenCalledTimes(1));
    expect(onChange).not.toHaveBeenCalled(); expect(mocks.deleteFile).not.toHaveBeenCalled();
  });
  it.each(['single', 'multiple', 'table'] as const)('clears only the confirmed %s working answer, not stored bytes', async mode => {
    const onChange = renderFiles(mode);
    fireEvent.click(screen.getByRole('button', { name: 'Remove minutes.docx' }));
    await waitFor(() => expect(screen.queryByRole('button', { name: 'Remove minutes.docx' })).toBeNull());
    expect(mocks.confirm).toHaveBeenCalledTimes(1);
    expect(mocks.deleteFile).not.toHaveBeenCalled();
    expect(onChange).toHaveBeenCalled();
    const answer = onChange.mock.calls.at(-1)?.[0]?.evidence;
    if (mode === 'single') expect(answer).toBe('');
    if (mode === 'multiple') expect(answer).toEqual([expect.objectContaining({ name: 'capital.xlsx', groupId: 'group-2' })]);
    if (mode === 'table') expect(answer).toEqual([{ branch: 'Castries', document: '' }]);
  });
  it.each(['single', 'multiple', 'table'] as const)('has no %s removal in read-only mode', mode => {
    renderFiles(mode, true);
    expect(screen.queryByRole('button', { name: /^Remove / })).toBeNull();
    expect(mocks.deleteFile).not.toHaveBeenCalled();
  });
});