import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { RemoveFileButton } from '@/components/shared/RemoveFileButton';
import { AttachmentList } from '@/components/shared/AttachmentList';
import { PaymentAttachments } from '@/components/payments/PaymentAttachments';
import { DocumentsStep } from '@/components/registration/DocumentsStep';

const mocks = vi.hoisted(() => ({
  confirm: vi.fn(), error: vi.fn(), success: vi.fn(), info: vi.fn(), deleted: vi.fn(),
  userId: 'applicant-1', fail: false, emptyDelete: false,
  rows: [] as Array<Record<string, unknown>>,
}));
vi.mock('sweetalert2', () => ({ default: { fire: mocks.confirm } }));
vi.mock('sonner', () => ({ toast: { error: mocks.error, success: mocks.success, info: mocks.info } }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: { id: mocks.userId } }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: {
  from: (table: string) => {
    let deleting = false;
    const filters: Record<string, unknown> = {};
    const result = () => {
      if (deleting) {
        mocks.deleted(table, filters);
        return { data: mocks.emptyDelete ? [] : [{ id: filters.id }], error: mocks.fail ? { message: 'Removal refused' } : null };
      }
      return { data: mocks.rows.filter(row => row.table === table && Object.entries(filters).every(([key, value]) => row[key] === value)), error: null };
    };
    const query = {
      select: () => query, eq: (key: string, value: unknown) => { filters[key] = value; return query; },
      order: () => query, delete: () => { deleting = true; return query; },
      then: (resolve: (value: ReturnType<typeof result>) => unknown) => Promise.resolve(result()).then(resolve),
    };
    return query;
  },
} }));

beforeEach(() => {
  vi.clearAllMocks();
  mocks.confirm.mockResolvedValue({ isConfirmed: true });
  mocks.userId = 'applicant-1'; mocks.fail = false; mocks.emptyDelete = false;
  mocks.rows = [{ table: 'file_uploads', id: 'upload-1', entity_type: 'application', entity_id: 'app-1',
    uploaded_by: 'applicant-1', file_name: 'Board minutes.DOCX', file_path: 'private/minutes.docx',
    file_size: 100, mime_type: '', created_at: '2026-12-11' }];
});

describe('confirmation-backed document removal', () => {
  it('does not remove a file when the confirmation is cancelled', async () => {
    mocks.confirm.mockResolvedValue({ isConfirmed: false });
    const remove = vi.fn();
    render(<RemoveFileButton name="minutes.docx" onRemove={remove} />);
    fireEvent.click(screen.getByRole('button', { name: 'Remove minutes.docx' }));
    await waitFor(() => expect(mocks.confirm).toHaveBeenCalledTimes(1));
    expect(remove).not.toHaveBeenCalled();
  });

  it('calls removal once after confirmation even on repeated clicks', async () => {
    let finish: (() => void) | undefined;
    const remove = vi.fn(() => new Promise<void>(resolve => { finish = resolve; }));
    render(<RemoveFileButton name="minutes.docx" onRemove={remove} />);
    const button = screen.getByRole('button', { name: 'Remove minutes.docx' });
    fireEvent.click(button); fireEvent.click(button);
    await waitFor(() => expect(remove).toHaveBeenCalledTimes(1));
    expect(mocks.confirm).toHaveBeenCalledTimes(1);
    finish?.();
    await waitFor(() => expect(button).toBeEnabled());
  });

  it('does not invoke removal while the upload control is disabled', () => {
    const remove = vi.fn();
    render(<RemoveFileButton name="minutes.docx" onRemove={remove} disabled />);
    fireEvent.click(screen.getByRole('button', { name: 'Remove minutes.docx' }));
    expect(mocks.confirm).not.toHaveBeenCalled(); expect(remove).not.toHaveBeenCalled();
  });

  it.each(['file_uploads', 'documents'])('removes only the confirmed own %s attachment and keeps other rows', async table => {
    mocks.rows[0].table = table;
    mocks.rows.push({ ...mocks.rows[0], id: 'upload-2', file_name: 'capital.xlsx' });
    render(<AttachmentList entityType="application" entityId="app-1" canRemove />);
    fireEvent.click(await screen.findByRole('button', { name: 'Remove Board minutes.DOCX' }));
    await waitFor(() => expect(mocks.deleted).toHaveBeenCalledWith(table, {
      id: 'upload-1', entity_type: 'application', entity_id: 'app-1', uploaded_by: 'applicant-1',
    }));
    await waitFor(() => expect(screen.queryByRole('button', { name: 'Remove Board minutes.DOCX' })).toBeNull());
    expect(screen.getByRole('button', { name: 'Remove capital.xlsx' })).toBeTruthy();
  });

  it.each(['refusal', 'no matching row'])('keeps the attachment on a server %s', async failure => {
    mocks.fail = failure === 'refusal'; mocks.emptyDelete = failure === 'no matching row';
    render(<AttachmentList entityType="application" entityId="app-1" canRemove />);
    fireEvent.click(await screen.findByRole('button', { name: 'Remove Board minutes.DOCX' }));
    await waitFor(() => expect(mocks.error).toHaveBeenCalledTimes(1));
    expect(screen.getByRole('button', { name: 'Remove Board minutes.DOCX' })).toBeEnabled();
    expect(mocks.success).not.toHaveBeenCalled();
  });

  it('never removes from the default read-only list', async () => {
    render(<AttachmentList entityType="application" entityId="app-1" />);
    await screen.findByRole('button', { name: 'Download Board minutes.DOCX' });
    expect(screen.queryByRole('button', { name: /^Remove / })).toBeNull();
    expect(screen.queryByRole('button', { name: /^Replace / })).toBeNull();
    expect(mocks.deleted).not.toHaveBeenCalled();
  });

  it('does not offer another uploader’s removal action', async () => {
    mocks.rows[0].uploaded_by = 'another-applicant';
    render(<AttachmentList entityType="application" entityId="app-1" canRemove />);
    await screen.findByRole('button', { name: 'Download Board minutes.DOCX' });
    expect(screen.queryByRole('button', { name: /^Remove / })).toBeNull();
    expect(screen.queryByRole('button', { name: /^Replace / })).toBeNull();
    expect(mocks.deleted).not.toHaveBeenCalled();
  });

  it('keeps form-field files in the list until removed from their actual answer', async () => {
    mocks.rows[0].entity_type = 'form_field';
    render(<AttachmentList entityType="application" entityId="app-1" canRemove includeFormFields />);
    await screen.findByRole('button', { name: 'Download Board minutes.DOCX' });
    expect(screen.queryByRole('button', { name: /^Remove / })).toBeNull();
    expect(screen.queryByRole('button', { name: /^Replace / })).toBeNull();
    expect(mocks.deleted).not.toHaveBeenCalled();
  });

  it('removes own payment proof only after confirmation and within the current payment', async () => {
    mocks.rows = [{ ...mocks.rows[0], table: 'payment_attachments', payment_id: 'payment-1', bucket_name: 'payment-documents' }];
    render(<PaymentAttachments paymentId="payment-1" />);
    fireEvent.click(await screen.findByRole('button', { name: 'Remove Board minutes.DOCX' }));
    await waitFor(() => expect(mocks.deleted).toHaveBeenCalledWith('payment_attachments', {
      id: 'upload-1', payment_id: 'payment-1', uploaded_by: 'applicant-1',
    }));
    expect(mocks.confirm).toHaveBeenCalledTimes(1);
  });

  it('never removes proof from a read-only payment screen', async () => {
    mocks.rows = [{ ...mocks.rows[0], table: 'payment_attachments', payment_id: 'payment-1', bucket_name: 'payment-documents' }];
    render(<PaymentAttachments paymentId="payment-1" readOnly />);
    await screen.findByRole('button', { name: 'Download Board minutes.DOCX' });
    expect(screen.queryByRole('button', { name: /^Remove / })).toBeNull();
  });

  it('removes a confirmed registration document through its existing answer callback', async () => {
    const remove = vi.fn();
    render(<DocumentsStep documents={[{ id: 'registration-1', name: 'certificate.pdf', path: 'private/certificate.pdf',
      type: 'application/pdf', size: 100, label: 'Certificate' }]} onAddDocument={vi.fn()} onRemoveDocument={remove}
      errors={{}} documentTypes={[{ label: 'Certificate', required: true, allowedTypes: ['.pdf'], maxSizeMB: 5 }]} />);
    fireEvent.click(screen.getAllByRole('button', { name: 'Remove certificate.pdf' })[0]);
    await waitFor(() => expect(remove).toHaveBeenCalledWith('registration-1'));
    expect(mocks.confirm).toHaveBeenCalledTimes(1);
    expect(mocks.deleted).not.toHaveBeenCalled();
  });
});