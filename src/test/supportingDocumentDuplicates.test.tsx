import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { BatchDocumentUpload } from '@/components/shared/BatchDocumentUpload';
import { DocumentUpload } from '@/components/documents/DocumentUpload';
import { checkSupportingDocumentDuplicates, partitionDocumentFiles } from '@/lib/supportingDocumentDuplicates';

const mocks = vi.hoisted(() => ({
  rows: [] as Array<Record<string, unknown>>,
  readError: false, storage: vi.fn(), inserted: vi.fn(), secureUpload: vi.fn(), error: vi.fn(), success: vi.fn(),
}));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: { id: 'owner' } }) }));
vi.mock('sonner', () => ({ toast: { error: mocks.error, success: mocks.success } }));
vi.mock('@/lib/secureFileUpload', async importOriginal => ({ ...await importOriginal<typeof import('@/lib/secureFileUpload')>(), secureUpload: mocks.secureUpload }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: {
  storage: { from: () => ({ upload: mocks.storage, remove: vi.fn() }) },
  from: (table: string) => {
    const filters: Record<string, unknown> = {}; let inserted: Record<string, unknown> | undefined;
    const query = {
      select: () => query,
      eq: (key: string, value: unknown) => { filters[key] = value; return query; },
      is: (key: string, value: unknown) => { filters[key] = value; return query; },
      in: (key: string, value: unknown[]) => { filters[key] = value; return query; },
      order: () => query,
      insert: (value: Record<string, unknown>) => { inserted = value; return query; },
      single: async () => { mocks.inserted(inserted); return { data: { id: 'new-upload' }, error: null }; },
      then: (resolve: (value: unknown) => unknown) => Promise.resolve({
        data: mocks.rows.filter(row => row.table === table && Object.entries(filters).every(([key, value]) => Array.isArray(value) ? value.includes(row[key]) : row[key] === value)),
        error: mocks.readError ? { message: 'Not authorized' } : null,
      }).then(resolve),
    };
    return query;
  },
} }));
const file = (name: string, text = 'evidence') => new File([`%PDF-1.7 ${text}`], name, { type: 'application/pdf' });
beforeEach(() => {
  vi.clearAllMocks(); mocks.rows = []; mocks.readError = false;
  mocks.storage.mockResolvedValue({ error: null }); mocks.secureUpload.mockResolvedValue({ success: true });
});

describe('shared supporting document filename rule', () => {
  it('matches uppercase extensions and surrounding whitespace even when file size differs', () => {
    const candidate = file('Board.PDF', 'new content');
    expect(partitionDocumentFiles([candidate], [' board.pdf ']).duplicates).toEqual([candidate]);
  });
  it('prevents duplicate selections and files already in the queue', () => {
    const a = file('A.pdf'), b = file('a.PDF'), c = file('B.pdf');
    expect(partitionDocumentFiles([a, b, c], [], ['b.pdf'])).toEqual({ accepted: [a], duplicates: [b, c] });
  });
  it.each(['documents', 'file_uploads'])('checks existing %s attachments without needing MIME metadata', async table => {
    mocks.rows = [{ table, entity_type: 'application', entity_id: 'app', file_name: 'Old.PDF' }];
    expect((await checkSupportingDocumentDuplicates([file('old.pdf')], 'application', 'app')).accepted).toHaveLength(0);
  });
  it('does not mix other applications or entity types into the check', async () => {
    mocks.rows = [{ table: 'documents', entity_type: 'application', entity_id: 'other', file_name: 'A.pdf' },
      { table: 'file_uploads', entity_type: 'complaint', entity_id: 'app', file_name: 'A.pdf' }];
    expect((await checkSupportingDocumentDuplicates([file('A.pdf')], 'application', 'app')).accepted).toHaveLength(1);
  });
  it('recognizes files already displayed from form answers', async () => {
    mocks.rows = [{ table: 'file_uploads', entity_type: 'form_field', entity_id: 'app', file_name: 'Board.pdf' }];
    expect((await checkSupportingDocumentDuplicates([file('BOARD.PDF')], 'application', 'app')).duplicates).toHaveLength(1);
  });
  it('recognizes the current versioned document and excludes a deleted version', async () => {
    mocks.rows = [{ table: 'document_groups', id: 'group', current_version_id: 'current', entity_type: 'application', entity_id: 'app' },
      { table: 'document_versions', id: 'current', group_id: 'group', original_file_name: 'Current.pdf', is_deleted: false },
      { table: 'document_versions', id: 'deleted', group_id: 'group', original_file_name: 'Deleted.pdf', is_deleted: true }];
    const result = await checkSupportingDocumentDuplicates([file('CURRENT.PDF'), file('Deleted.pdf')], 'application', 'app');
    expect(result.duplicates.map(file => file.name)).toEqual(['CURRENT.PDF']);
    expect(result.accepted.map(file => file.name)).toEqual(['Deleted.pdf']);
  });
  it('fails closed when existing documents cannot be read', async () => {
    mocks.readError = true;
    await expect(checkSupportingDocumentDuplicates([file('A.pdf')], 'application', 'app')).rejects.toThrow('Unable to check');
  });
});

describe.each(['batch', 'standard'] as const)('%s supporting document queue', mode => {
  const setup = () => mode === 'batch'
    ? render(<BatchDocumentUpload entityType="application" entityId="app" userId="owner" />)
    : render(<DocumentUpload entityType="application" entityId="app" onUploaded={vi.fn()} />);
  const selectFiles = (files: File[]) => fireEvent.change(screen.getByLabelText(mode === 'batch' ? 'Select batch supporting documents' : 'Select supporting documents'), { target: { files } });
  it('rejects an already uploaded document before it enters the queue', async () => {
    mocks.rows = [{ table: 'documents', entity_type: 'application', entity_id: 'app', file_name: 'Board.pdf' }];
    setup(); selectFiles([file('Board.PDF')]);
    expect(await screen.findByRole('alert')).toHaveTextContent('Use Replace');
    expect(screen.queryByRole('button', { name: 'Remove Board.PDF' })).toBeNull();
    expect(mocks.storage).not.toHaveBeenCalled(); expect(mocks.secureUpload).not.toHaveBeenCalled();
  });
  it('keeps a new file from a mixed selection while excluding the duplicate', async () => {
    mocks.rows = [{ table: 'file_uploads', entity_type: 'application', entity_id: 'app', file_name: 'Old.pdf' }];
    setup(); selectFiles([file('old.PDF'), file('New.pdf')]);
    await screen.findByRole('button', { name: 'Remove New.pdf' });
    expect(screen.queryByRole('button', { name: 'Remove old.PDF' })).toBeNull();
  });
  it('does not add the same filename again within the queue', async () => {
    setup(); selectFiles([file('Board.pdf')]); await screen.findByRole('button', { name: 'Remove Board.pdf' });
    selectFiles([file('BOARD.PDF')]);
    await screen.findByRole('alert'); expect(screen.getAllByRole('button', { name: /^Remove / })).toHaveLength(1);
  });
  it('rechecks at Upload when the other uploader has since saved the document', async () => {
    setup(); selectFiles([file('Board.pdf')]); await screen.findByRole('button', { name: 'Remove Board.pdf' });
    mocks.rows = [{ table: 'file_uploads', entity_type: 'application', entity_id: 'app', file_name: 'Board.pdf' }];
    fireEvent.click(screen.getByRole('button', { name: /^Upload/ }));
    await screen.findByRole('alert');
    await waitFor(() => expect(screen.queryByRole('button', { name: 'Remove Board.pdf' })).toBeNull());
    expect(mocks.storage).not.toHaveBeenCalled(); expect(mocks.secureUpload).not.toHaveBeenCalled();
  });
  it('blocks staging when the existing attachment check fails', async () => {
    mocks.readError = true; setup(); selectFiles([file('Board.pdf')]);
    expect(await screen.findByRole('alert')).toHaveTextContent('Unable to check existing documents');
    expect(screen.queryByRole('button', { name: 'Remove Board.pdf' })).toBeNull();
  });
  it('uploads a unique document normally', async () => {
    setup(); selectFiles([file('Unique.pdf')]); await screen.findByRole('button', { name: 'Remove Unique.pdf' });
    fireEvent.click(screen.getByRole('button', { name: /^Upload/ }));
    await waitFor(() => expect(mode === 'batch' ? mocks.storage : mocks.secureUpload).toHaveBeenCalledOnce());
    await waitFor(() => expect(screen.queryByRole('button', { name: 'Remove Unique.pdf' })).toBeNull());
  });
  it('retains the queue without uploading when the final check fails', async () => {
    setup(); selectFiles([file('Board.pdf')]); await screen.findByRole('button', { name: 'Remove Board.pdf' });
    mocks.readError = true;
    fireEvent.click(screen.getByRole('button', { name: /^Upload/ }));
    await screen.findByRole('alert');
    expect(screen.getByRole('button', { name: 'Remove Board.pdf' })).toBeEnabled();
    expect(mocks.storage).not.toHaveBeenCalled(); expect(mocks.secureUpload).not.toHaveBeenCalled();
  });
  it('removes completed uploads and retains failures so retry cannot repeat successful files', async () => {
    if (mode === 'batch') mocks.storage.mockResolvedValueOnce({ error: null }).mockResolvedValueOnce({ error: { message: 'Failed' } });
    else mocks.secureUpload.mockResolvedValueOnce({ success: true }).mockResolvedValueOnce({ success: false, error: 'Failed' });
    setup(); selectFiles([file('First.pdf'), file('Second.pdf')]); await screen.findByRole('button', { name: 'Remove Second.pdf' });
    fireEvent.click(screen.getByRole('button', { name: /^Upload/ }));
    await waitFor(() => expect(mocks.error).toHaveBeenCalled());
    expect(screen.queryByRole('button', { name: 'Remove First.pdf' })).toBeNull();
    expect(screen.getByRole('button', { name: 'Remove Second.pdf' })).toBeEnabled();
    fireEvent.click(screen.getByRole('button', { name: /^Upload/ }));
    await waitFor(() => expect(mode === 'batch' ? mocks.storage : mocks.secureUpload).toHaveBeenCalledTimes(3));
    await waitFor(() => expect(screen.queryByRole('button', { name: 'Remove Second.pdf' })).toBeNull());
  });
});