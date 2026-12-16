import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { ApplicationDocumentsPanel } from '@/components/applications/ApplicationDocumentsPanel';

const mocks = vi.hoisted(() => ({
  rows: [] as Array<Record<string, unknown>>,
  queries: [] as Array<{ table: string; filters: Record<string, unknown> }>,
  fileUrl: vi.fn(),
  fetch: vi.fn(),
  pdf: vi.fn(),
}));

vi.mock('@/lib/accessCheckedFile', async original => ({
  ...await original<typeof import('@/lib/accessCheckedFile')>(),
  accessCheckedFileUrl: mocks.fileUrl,
}));
vi.mock('@/components/documents/PdfDocumentPreview', () => ({
  PdfDocumentPreview: ({ url }: { url: string }) => { mocks.pdf(url); return <div>PDF preview</div>; },
}));

vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    from: (table: string) => {
      const filters: Record<string, unknown> = {};
      const query = {
        select: () => query,
        eq: (key: string, value: unknown) => { filters[key] = value; return query; },
        is: (key: string, value: unknown) => { filters[key] = value; return query; },
        in: (key: string, value: unknown[]) => { filters[key] = value; return query; },
        order: () => query,
        then: (resolve: (value: unknown) => unknown) => {
          mocks.queries.push({ table, filters: { ...filters } });
          const rows = mocks.rows.filter(row => row.table === table && Object.entries(filters).every(([key, value]) => {
            if (Array.isArray(value)) return value.includes(row[key]);
            if (value === null) return row[key] == null;
            return row[key] === value;
          }));
          return Promise.resolve({ data: rows, error: null }).then(resolve);
        },
      };
      return query;
    },
  },
}));

const supportingGroup = {
  table: 'document_groups', id: 'support-group', entity_type: 'application', entity_id: 'app-1',
  document_type: 'supporting_document', display_name: 'Board resolution.pdf', current_version_id: 'support-version',
  form_id: null, field_id: null, created_at: '2026-12-16T04:00:00Z', updated_at: '2026-12-16T04:00:00Z',
};
const supportingVersion = {
  table: 'document_versions', id: 'support-version', group_id: 'support-group', version: 1,
  bucket: 'secure-documents', storage_path: 'owner/application/app-1/board.pdf',
  original_file_name: 'Board resolution.pdf', safe_file_name: 'Board_resolution.pdf', file_size: 1024,
  mime_type: 'application/pdf', created_at: '2026-12-16T04:00:00Z', is_deleted: false,
  file_upload_id: 'support-version-upload',
};

beforeEach(() => {
  vi.clearAllMocks();
  mocks.queries = [];
  mocks.fileUrl.mockResolvedValue({ data: { signedUrl: 'blob:authorized-supporting-file' }, error: null });
  mocks.fetch.mockResolvedValue({ ok: true, blob: async () => new Blob(['%PDF-1.7 supporting']) });
  vi.stubGlobal('fetch', mocks.fetch);
  vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: vi.fn(() => 'blob:preview'), revokeObjectURL: vi.fn() }));
  mocks.rows = [
    supportingGroup,
    { ...supportingGroup, id: 'form-group', document_type: 'business_plan_document', display_name: 'Form business plan.pdf', current_version_id: 'form-version', form_id: 'form-1', field_id: 'field-1' },
    supportingVersion,
    { ...supportingVersion, id: 'form-version', group_id: 'form-group', file_upload_id: 'form-version-upload', storage_path: 'owner/form-management/application/app-1/business.pdf', original_file_name: 'Form business plan.pdf' },
    { table: 'file_uploads', id: 'support-upload', entity_type: 'application', entity_id: 'app-1', file_name: 'Identity proof.pdf', file_path: 'owner/application/app-1/identity.pdf', file_size: 2048, mime_type: 'application/pdf', created_at: '2026-12-16T03:00:00Z' },
    { table: 'file_uploads', id: 'form-version-upload', entity_type: 'application', entity_id: 'app-1', file_name: 'Form business plan.pdf', file_path: 'owner/form-management/application/app-1/business.pdf', file_size: 2048, mime_type: 'application/pdf', created_at: '2026-12-16T03:00:00Z' },
    { table: 'file_uploads', id: 'old-versioned-form', entity_type: 'application', entity_id: 'app-1', file_name: 'Old form answer.pdf', file_path: 'owner/form-management/application/app-1/old.pdf', file_size: 2048, mime_type: 'application/pdf', created_at: '2026-12-16T03:00:00Z' },
    { table: 'file_uploads', id: 'form-upload', entity_type: 'form_field', entity_id: 'app-1', file_name: 'Legacy form upload.pdf', file_path: 'owner/form-files/app-1/legacy.pdf', file_size: 2048, mime_type: 'application/pdf', created_at: '2026-12-16T03:00:00Z' },
  ];
});

describe('application Documents tab', () => {
  it('lists only supporting documents and keeps their preview and download actions', async () => {
    render(<ApplicationDocumentsPanel applicationId="app-1" />);

    expect(await screen.findByText('Supporting Documents')).toBeInTheDocument();
    expect(screen.getByText('Board resolution.pdf')).toBeInTheDocument();
    expect(screen.getByText('Identity proof.pdf')).toBeInTheDocument();
    expect(screen.queryByText('Form business plan.pdf')).not.toBeInTheDocument();
    expect(screen.queryByText('Old form answer.pdf')).not.toBeInTheDocument();
    expect(screen.queryByText('Legacy form upload.pdf')).not.toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Preview Board resolution.pdf' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Download Board resolution.pdf' })).toBeInTheDocument();
    expect(mocks.queries.filter(query => query.table === 'file_uploads')).toEqual([
      expect.objectContaining({ filters: expect.objectContaining({ entity_type: 'application', entity_id: 'app-1' }) }),
    ]);
    expect(mocks.queries.find(query => query.table === 'document_groups')?.filters).toMatchObject({ entity_type: 'application', entity_id: 'app-1' });
  });

  it('opens a supporting PDF preview through a fresh access check', async () => {
    render(<ApplicationDocumentsPanel applicationId="app-1" />);

    fireEvent.click(await screen.findByRole('button', { name: 'Preview Board resolution.pdf' }));
    expect(await screen.findByRole('dialog')).toBeInTheDocument();
    expect(screen.getByText('PDF preview')).toBeInTheDocument();
    await waitFor(() => expect(mocks.pdf).toHaveBeenCalledWith('blob:preview'));
    expect(mocks.fileUrl).toHaveBeenCalledWith('secure-documents', 'owner/application/app-1/board.pdf');
    expect(mocks.fetch).toHaveBeenCalledWith('blob:authorized-supporting-file');
  });

  it('shows the supporting-document empty state when no supporting uploads exist', async () => {
    mocks.rows = mocks.rows.filter(row => !['support-group', 'support-version', 'support-upload'].includes(String(row.id)));
    render(<ApplicationDocumentsPanel applicationId="app-1" />);

    expect(await screen.findByText('No supporting documents have been uploaded.')).toBeInTheDocument();
    expect(screen.queryByText('Form business plan.pdf')).not.toBeInTheDocument();
    expect(screen.queryByText('Legacy form upload.pdf')).not.toBeInTheDocument();
  });
});
