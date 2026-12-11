import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';

const access = vi.hoisted(() => ({ path: vi.fn(), refresh: vi.fn(), error: vi.fn(), pdf: vi.fn(), save: vi.fn(), fetch: vi.fn() }));
vi.mock('@/lib/accessCheckedFile', async (original) => ({ ...await original<typeof import('@/lib/accessCheckedFile')>(), saveBlobAs: access.save }));
vi.mock('@/components/documents/PdfDocumentPreview', () => ({ PdfDocumentPreview: ({ url }: { url: string }) => { access.pdf(url); return null; } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: null }) }));
vi.mock('sonner', () => ({ toast: Object.assign(vi.fn(), { error: access.error, success: vi.fn() }) }));
vi.mock('@/lib/formFileUpload', async (original) => ({
  ...await original<typeof import('@/lib/formFileUpload')>(),
  resolveFormFileStoragePath: access.path,
  refreshFormFileUrl: access.refresh,
}));

function renderAttachment(extension: string, multiple: boolean) {
  const attachment = { name: `officers.${extension}`, type: '', size: 100, filePath: '', versionId: 'version-1', url: 'https://expired.example/file' };
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(<QueryClientProvider client={client}><FormRenderer
    formName="Fit & Proper" sections={[{ id: 's1', title: 'Governance', sortOrder: 0, isRepeatable: false, fields: [
      { id: 'cv', fieldName: 'cv', label: 'Curricula vitae', type: 'file', required: true, allowMultiple: multiple },
    ] }] as Parameters<typeof FormRenderer>[0]['sections']}
    initialData={{ cv: multiple ? [attachment] : attachment }} onSaveDraft={() => {}} onSubmit={() => {}}
  /></QueryClientProvider>);
}

beforeEach(() => {
  vi.clearAllMocks();
  access.path.mockResolvedValue('officers/current-version');
  access.refresh.mockResolvedValue('blob:http://localhost/authorized-file');
  access.fetch.mockResolvedValue({ ok: true, blob: async () => new Blob(['stored bytes']) });
  vi.stubGlobal('fetch', access.fetch);
  vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: vi.fn(() => 'blob:preview'), revokeObjectURL: vi.fn() }));
});

describe('form attachment access and delivery', () => {
  it.each([false, true])('resolves the stored version and prepares an authorized Office download (multiple=%s)', async (multiple) => {
    renderAttachment('xlsx', multiple);
    fireEvent.click(screen.getByRole('button', { name: 'Download officers.xlsx' }));
    await waitFor(() => expect(access.refresh).toHaveBeenCalledWith('officers/current-version'));
    await waitFor(() => expect(access.save).toHaveBeenCalledWith(expect.any(Blob), 'officers.xlsx'));
    expect(access.fetch).toHaveBeenCalledWith('blob:http://localhost/authorized-file');
    expect(screen.queryByRole('button', { name: 'Preview officers.xlsx' })).toBeNull();
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(access.path).toHaveBeenCalledWith(expect.objectContaining({ versionId: 'version-1' }));
  });
  it('does not fall back to a cached URL when the stored file access is refused', async () => {
    access.refresh.mockResolvedValue('');
    renderAttachment('docx', true);
    fireEvent.click(screen.getByRole('button', { name: 'Download officers.docx' }));
    await waitFor(() => expect(access.error).toHaveBeenCalled());
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(access.save).not.toHaveBeenCalled();
    expect(access.fetch).not.toHaveBeenCalled();
  });
  it('retains fresh access checks for PDF previews', async () => {
    renderAttachment('pdf', false);
    fireEvent.click(screen.getByRole('button', { name: 'Preview officers.pdf' }));
    await waitFor(() => expect(access.refresh).toHaveBeenCalledWith('officers/current-version'));
    await waitFor(() => expect(access.pdf).toHaveBeenCalledWith('blob:preview'));
    expect(access.fetch).toHaveBeenCalledWith('blob:http://localhost/authorized-file');
    expect(screen.getByRole('button', { name: 'Download officers.pdf', hidden: true })).toBeTruthy();
  });
});