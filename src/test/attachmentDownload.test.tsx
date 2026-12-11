import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { AttachmentDisplay } from '@/components/registration/AttachmentDisplay';
import { PaymentAttachments } from '@/components/payments/PaymentAttachments';

const mocks = vi.hoisted(() => ({ access: vi.fn(), save: vi.fn(), error: vi.fn() }));
vi.mock('@/lib/accessCheckedFile', () => ({ accessCheckedFileUrl: mocks.access, saveBlobAs: mocks.save }));
vi.mock('sonner', () => ({ toast: { error: mocks.error } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: { id: 'officer' } }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { from: () => ({ select: () => ({ eq: () => ({
  order: async () => ({ data: [{ id: 'proof-1', payment_id: 'payment-1', file_name: 'proof.png',
    file_path: 'proof.png', file_size: 32, mime_type: 'image/png', bucket_name: 'secure-documents',
    uploaded_by: 'other', created_at: '2026-12-08T00:00:00Z' }] }),
}) }) }) } }));

describe('attachment download versus preview', () => {
  beforeEach(() => { vi.clearAllMocks(); vi.unstubAllGlobals(); });

  it('saves URL-only registration attachments instead of navigating to their storage URL', async () => {
    const blob = new Blob(['document']);
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, blob: async () => blob }));
    render(<AttachmentDisplay value={{ name: 'document.pdf', url: 'https://storage.example.com/document.pdf' }} />);
    fireEvent.click(screen.getByRole('button', { name: 'Download document.pdf' }));
    await waitFor(() => expect(mocks.save).toHaveBeenCalledWith(blob, 'document.pdf'));
  });

  it('saves payment proof bytes while retaining the separate preview action', async () => {
    const blob = new Blob(['image'], { type: 'image/png' });
    mocks.access.mockResolvedValue({ data: { signedUrl: 'blob:proof' } });
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, blob: async () => blob }));
    const open = vi.spyOn(window, 'open').mockImplementation(() => null);
    vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: vi.fn(() => 'blob:preview'), revokeObjectURL: vi.fn() }));
    render(<PaymentAttachments paymentId="payment-1" readOnly />);
    fireEvent.click(await screen.findByTitle('Download'));
    await waitFor(() => expect(mocks.save).toHaveBeenCalledWith(blob, 'proof.png'));
    expect(screen.queryByRole('dialog')).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: 'Preview proof.png' }));
    const image = await screen.findByRole('img', { name: 'proof.png' });
    expect(image.getAttribute('src')).toBe('blob:preview');
    expect(mocks.access).toHaveBeenCalledTimes(2);
    expect(open).not.toHaveBeenCalled();
    open.mockRestore();
  });
});