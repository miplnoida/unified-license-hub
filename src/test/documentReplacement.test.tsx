import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { ReplaceFileButton } from '@/components/shared/ReplaceFileButton';
import { replaceSupportingDocument } from '@/lib/replaceSupportingDocument';

const mocks = vi.hoisted(() => ({ upload: vi.fn(), detach: vi.fn(), confirm: vi.fn(), error: vi.fn(), filters: {} as Record<string, unknown> }));
vi.mock('sweetalert2', () => ({ default: { fire: mocks.confirm } }));
vi.mock('sonner', () => ({ toast: { error: mocks.error } }));
vi.mock('@/lib/secureFileUpload', async importOriginal => ({
  ...await importOriginal<typeof import('@/lib/secureFileUpload')>(), secureUpload: mocks.upload,
}));
vi.mock('@/integrations/supabase/client', () => ({ supabase: {
  from: (table: string) => {
    const query = { delete: () => query, eq: (key: string, value: unknown) => { mocks.filters[key] = value; return query; },
      select: () => { mocks.detach(table, { ...mocks.filters }); return Promise.resolve(mocks.detach.mock.results.at(-1)?.value); } };
    return query;
  },
} }));
const file = new File(['%PDF-1.7 replacement'], 'Updated.pdf', { type: 'application/pdf' });
const attachment = { id: 'original', source: 'file_uploads' as const, uploaded_by: 'owner', entity_type: 'application' };
const scope = { userId: 'owner', entityType: 'application', entityId: 'application-1' };
beforeEach(() => {
  vi.clearAllMocks(); mocks.filters = {};
  mocks.confirm.mockResolvedValue({ isConfirmed: true });
  mocks.upload.mockResolvedValue({ success: true, fileUploadId: 'replacement' });
  mocks.detach.mockReturnValue({ data: [{ id: 'original' }], error: null });
});
describe('supporting document replacement', () => {
  it('opens an enabled picker directly from the warning confirmation and accepts a different file', async () => {
    const replace = vi.fn().mockResolvedValue(undefined);
    render(<ReplaceFileButton name="Original.pdf" onReplace={replace} />);
    const chooser = screen.getByLabelText('Replacement file for Original.pdf');
    const click = vi.spyOn(chooser, 'click');
    mocks.confirm.mockImplementationOnce(async options => {
      expect(chooser).toBeEnabled();
      options.preConfirm();
      expect(click).toHaveBeenCalledOnce();
      return { isConfirmed: true };
    });
    fireEvent.change(chooser, { target: { files: [new File(['%PDF-1.7 original'], 'Original.pdf', { type: 'application/pdf' })] } });
    await waitFor(() => expect(click).toHaveBeenCalledOnce());
    await waitFor(() => expect(screen.getByRole('button', { name: 'Replace Original.pdf' })).toBeEnabled());
    expect(replace).not.toHaveBeenCalled();
    fireEvent.change(chooser, { target: { files: [file] } });
    await waitFor(() => expect(replace).toHaveBeenCalledExactlyOnceWith(file));
  });
  it('does not reopen the picker when the warning is dismissed', async () => {
    mocks.confirm.mockResolvedValueOnce({ isConfirmed: false });
    const replace = vi.fn();
    render(<ReplaceFileButton name="Original.pdf" onReplace={replace} />);
    const chooser = screen.getByLabelText('Replacement file for Original.pdf');
    const click = vi.spyOn(chooser, 'click');
    fireEvent.change(chooser, { target: { files: [new File(['%PDF-1.7 original'], 'Original.pdf', { type: 'application/pdf' })] } });
    await waitFor(() => expect(screen.getByRole('button', { name: 'Replace Original.pdf' })).toBeEnabled());
    expect(click).not.toHaveBeenCalled();
    expect(replace).not.toHaveBeenCalled();
  });
  it.each(['Original.pdf', 'ORIGINAL.PDF', ' original.pdf '])('blocks the same replacement filename %s without uploading', async name => {
    const replace = vi.fn();
    render(<ReplaceFileButton name="Original.pdf" onReplace={replace} />);
    fireEvent.change(screen.getByLabelText('Replacement file for Original.pdf'), {
      target: { files: [new File(['%PDF-1.7 different bytes'], name, { type: 'application/pdf' })] },
    });
    await waitFor(() => expect(mocks.confirm).toHaveBeenCalledOnce());
    await waitFor(() => expect(screen.getByRole('button', { name: 'Replace Original.pdf' })).toBeEnabled());
    expect(replace).not.toHaveBeenCalled();
    expect(mocks.upload).not.toHaveBeenCalled();
    expect(mocks.detach).not.toHaveBeenCalled();
  });
  it('allows a different filename after refusing the same filename', async () => {
    const replace = vi.fn().mockResolvedValue(undefined);
    render(<ReplaceFileButton name="Original.pdf" onReplace={replace} />);
    const chooser = screen.getByLabelText('Replacement file for Original.pdf');
    fireEvent.change(chooser, { target: { files: [new File(['%PDF-1.7 original'], 'Original.pdf', { type: 'application/pdf' })] } });
    await waitFor(() => expect(screen.getByRole('button', { name: 'Replace Original.pdf' })).toBeEnabled());
    fireEvent.change(chooser, { target: { files: [file] } });
    await waitFor(() => expect(replace).toHaveBeenCalledExactlyOnceWith(file));
  });
  it.each(['documents', 'file_uploads'] as const)('uploads before detaching the exact own %s row', async source => {
    await replaceSupportingDocument(file, { ...attachment, source }, scope);
    expect(mocks.upload).toHaveBeenCalledWith(file, 'owner', 'application', 'application-1');
    expect(mocks.detach).toHaveBeenCalledWith(source, { id: 'original', entity_type: 'application', entity_id: 'application-1', uploaded_by: 'owner' });
    expect(mocks.upload.mock.invocationCallOrder[0]).toBeLessThan(mocks.detach.mock.invocationCallOrder[0]);
  });
  it('leaves the original attached when upload fails', async () => {
    mocks.upload.mockResolvedValue({ success: false, error: 'Upload refused' });
    await expect(replaceSupportingDocument(file, attachment, scope)).rejects.toThrow('Upload refused');
    expect(mocks.detach).not.toHaveBeenCalled();
  });
  it.each([{ data: [], error: null }, { data: null, error: { message: 'Refused' } }])('reports retained documents when detachment fails', async result => {
    mocks.detach.mockReturnValue(result);
    await expect(replaceSupportingDocument(file, attachment, scope)).rejects.toThrow('Both documents have been retained');
  });
  it.each([{ ...attachment, uploaded_by: 'another-user' }, { ...attachment, entity_type: 'form_field' }])('refuses another uploader or a form-field attachment', async row => {
    await expect(replaceSupportingDocument(file, row, scope)).rejects.toThrow('cannot be replaced');
    expect(mocks.upload).not.toHaveBeenCalled(); expect(mocks.detach).not.toHaveBeenCalled();
  });
  it('does not upload when the replacement confirmation is cancelled', async () => {
    mocks.confirm.mockResolvedValue({ isConfirmed: false }); const replace = vi.fn();
    render(<ReplaceFileButton name="Original.pdf" onReplace={replace} />);
    fireEvent.change(screen.getByLabelText('Replacement file for Original.pdf'), { target: { files: [file] } });
    await waitFor(() => expect(mocks.confirm).toHaveBeenCalledOnce());
    expect(replace).not.toHaveBeenCalled();
  });
  it('replaces once after confirmation', async () => {
    const replace = vi.fn().mockResolvedValue(undefined);
    render(<ReplaceFileButton name="Original.pdf" onReplace={replace} />);
    fireEvent.change(screen.getByLabelText('Replacement file for Original.pdf'), { target: { files: [file] } });
    await waitFor(() => expect(replace).toHaveBeenCalledExactlyOnceWith(file));
  });
  it('rejects an invalid file without confirmation or upload', async () => {
    const replace = vi.fn(); render(<ReplaceFileButton name="Original.pdf" onReplace={replace} />);
    fireEvent.change(screen.getByLabelText('Replacement file for Original.pdf'), { target: { files: [new File(['code'], 'file.exe')] } });
    expect(await screen.findByRole('alert')).toHaveTextContent('Invalid file format. Please upload a PNG, JPG, JPEG, DOC, DOCX, XLS, XLSX or PDF file.');
    expect(mocks.confirm).not.toHaveBeenCalled(); expect(replace).not.toHaveBeenCalled();
  });
  it('blocks replacement when externally disabled', () => {
    const replace = vi.fn(); render(<ReplaceFileButton name="Original.pdf" onReplace={replace} disabled />);
    fireEvent.change(screen.getByLabelText('Replacement file for Original.pdf'), { target: { files: [file] } });
    expect(mocks.confirm).not.toHaveBeenCalled(); expect(replace).not.toHaveBeenCalled();
  });
});