import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { DocumentsStep } from '@/components/registration/DocumentsStep';

const mocks = vi.hoisted(() => ({ sign: vi.fn(), save: vi.fn(), error: vi.fn() }));
vi.mock('@/lib/registrationFileAccess', () => ({
  signRegistrationFile: mocks.sign, recordRegistrationUpload: vi.fn(), registrationUploadFolder: vi.fn(),
}));
vi.mock('@/lib/accessCheckedFile', () => ({ saveBlobAs: mocks.save }));
vi.mock('sonner', () => ({ toast: { error: mocks.error } }));

describe('Supporting Documents download', () => {
  beforeEach(() => { vi.clearAllMocks(); vi.unstubAllGlobals(); });

  const renderDocument = () => render(<DocumentsStep
    documents={[{ id: 'file-1', name: 'certificate.pdf', size: 16, type: 'application/pdf',
      path: 'registrations/controlled/certificate.pdf', label: 'Certificate of Incorporation' }]}
    onAddDocument={vi.fn()} onRemoveDocument={vi.fn()} errors={{}}
  />);

  it('saves authorized bytes under the original filename', async () => {
    const blob = new Blob(['%PDF-1.4'], { type: 'application/pdf' });
    mocks.sign.mockResolvedValue('blob:authorized-file');
    const fetchFile = vi.fn().mockResolvedValue({ ok: true, blob: async () => blob });
    vi.stubGlobal('fetch', fetchFile);
    renderDocument();
    fireEvent.click(screen.getByRole('button', { name: 'Download certificate.pdf' }));
    await waitFor(() => expect(mocks.save).toHaveBeenCalledWith(blob, 'certificate.pdf'));
    expect(mocks.sign).toHaveBeenCalledWith('registrations/controlled/certificate.pdf', 300);
    expect(fetchFile).toHaveBeenCalledWith('blob:authorized-file');
  });

  it('never downloads when access is refused', async () => {
    mocks.sign.mockResolvedValue(null);
    const fetchFile = vi.fn();
    vi.stubGlobal('fetch', fetchFile);
    renderDocument();
    fireEvent.click(screen.getByRole('button', { name: 'Download certificate.pdf' }));
    await waitFor(() => expect(mocks.error).toHaveBeenCalled());
    expect(fetchFile).not.toHaveBeenCalled();
    expect(mocks.save).not.toHaveBeenCalled();
  });

  it('does not save an error response as a document', async () => {
    mocks.sign.mockResolvedValue('blob:authorized-file');
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: false }));
    renderDocument();
    fireEvent.click(screen.getByRole('button', { name: 'Download certificate.pdf' }));
    await waitFor(() => expect(mocks.error).toHaveBeenCalled());
    expect(mocks.save).not.toHaveBeenCalled();
  });
});