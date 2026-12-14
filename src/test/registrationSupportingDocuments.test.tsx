import { uploadAccept } from '@/lib/uploadRules';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';
import { DocumentsStep } from '@/components/registration/DocumentsStep';
import { EmailVerificationSection } from '@/components/registration/EmailVerificationSection';
import type { RegistrationFormData } from '@/hooks/useRegistrationForm';
import { supabase } from '@/integrations/supabase/client';
import { toast } from 'sonner';

vi.mock('sonner', () => ({ toast: { error: vi.fn(), warning: vi.fn(), success: vi.fn(), info: vi.fn() } }));

vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    functions: { invoke: vi.fn() },
    storage: { from: vi.fn() },
  },
}));

const emptyDocumentsProps = {
  documents: [],
  onAddDocument: vi.fn(),
  onRemoveDocument: vi.fn(),
  errors: {},
};

describe('registration verification and document guidance', () => {
  it('rejects WebP before uploading even when document configuration allows it', async () => {
    render(<DocumentsStep {...emptyDocumentsProps} documentTypes={[
      { label: 'Certificate', required: true, allowedTypes: ['.pdf', '.png', '.WEBP', 'image/webp', 'webp'], maxSizeMB: 5 },
    ]} />);
    const input = document.querySelector<HTMLInputElement>('#doc-upload');
    if (!input) throw new Error('Missing upload input');
    for (const file of [
      new File(['image'], 'photo.webp', { type: 'image/webp' }),
      new File(['image'], 'photo.WEBP', { type: '' }),
      new File(['image'], 'photo.png', { type: 'image/webp' }),
    ]) fireEvent.change(input, { target: { files: [file] } });
    expect(await screen.findByRole('alert')).toHaveTextContent('Invalid file format. Please upload a PNG, JPG, JPEG, DOC, DOCX, XLS, XLSX or PDF file.');
    expect(supabase.storage.from).not.toHaveBeenCalled();
    expect(emptyDocumentsProps.onAddDocument).not.toHaveBeenCalled();
  });

  it('replaces the verification instruction after the email is verified', () => {
    const form = { email: 'person@example.com', emailVerified: true } as RegistrationFormData;
    render(
      <EmailVerificationSection
        form={form}
        errors={{}}
        setField={vi.fn()}
      />,
    );

    expect(screen.getByText('Your email address has been successfully verified.')).toBeInTheDocument();
    expect(screen.queryByText('Verify your email address to proceed with registration.')).not.toBeInTheDocument();
    expect(screen.getByText('Email Verified')).toBeInTheDocument();
  });

  it('uses the selected document type rules in every message and the file picker', async () => {
    render(
      <DocumentsStep
        {...emptyDocumentsProps}
        documentTypes={[
          { label: 'Certificate', required: true, allowedTypes: ['.pdf', '.jpg'], maxSizeMB: 5, visible: true },
          { label: 'Financial statements', required: false, allowedTypes: ['.xlsx', '.csv'], maxSizeMB: 20, visible: true },
        ]}
      />,
    );

    const certificateRules = 'Accepted formats: JPG, JPEG, PDF • Maximum file size: 5 MB per file.';
    expect(screen.getAllByText(certificateRules)).toHaveLength(2);
    expect(document.querySelector('#doc-upload')).toHaveAttribute('accept', '.jpg,.jpeg,.pdf,image/jpeg,application/pdf');

    fireEvent.change(screen.getByRole('combobox'), { target: { value: 'Financial statements' } });
    const statementRules = 'Accepted formats: XLSX • Maximum file size: 20 MB per file.';
    expect(screen.getAllByText(statementRules)).toHaveLength(2);
    expect(screen.queryByText(certificateRules)).not.toBeInTheDocument();
    expect(document.querySelector('#doc-upload')).toHaveAttribute('accept', '.xlsx,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');

    fireEvent.click(screen.getByRole('button', { name: /Security & file scanning/i }));
    await waitFor(() => expect(screen.getAllByText(statementRules)).toHaveLength(3));
  });

  it('marks required document fields and shows the missing file error inline', () => {
    render(
      <DocumentsStep
        {...emptyDocumentsProps}
        errors={{ 'document.certificate': 'Certificate is required' }}
        documentTypes={[
          { label: 'Certificate', required: true, allowedTypes: ['.pdf'], maxSizeMB: 5, visible: true },
        ]}
      />,
    );

    const typeLabel = document.querySelector('label[for="document-type"]');
    const fileLabel = document.querySelector('label[for="doc-upload"]');
    expect(typeLabel).toHaveTextContent('Document Type *');
    expect(fileLabel).toHaveTextContent('File *');
    expect(typeLabel?.querySelector('span')).toHaveClass('text-destructive');
    expect(fileLabel?.querySelector('span')).toHaveClass('text-destructive');
    expect(screen.getByRole('alert')).toHaveTextContent('Certificate is required');
    expect(screen.getByRole('button', { name: 'Choose File' })).toHaveAttribute('aria-invalid', 'true');
    expect(screen.getByRole('button', { name: 'Choose File' })).toHaveAttribute('aria-describedby', 'document-certificate-error');
  });

  it('does not mark an optional configured document file as required', () => {
    render(
      <DocumentsStep
        {...emptyDocumentsProps}
        documentTypes={[
          { label: 'Optional certificate', required: false, allowedTypes: ['.pdf'], maxSizeMB: 5, visible: true },
        ]}
      />,
    );

    expect(document.querySelector('label[for="document-type"]')).toHaveTextContent('Document Type *');
    expect(document.querySelector('label[for="doc-upload"]')).toHaveTextContent('File');
    expect(document.querySelector('label[for="doc-upload"] span')).not.toBeInTheDocument();
  });

  it('keeps the default guidance aligned with the default upload validation', () => {
    render(<DocumentsStep {...emptyDocumentsProps} />);

    const defaultRules = 'Accepted formats: PNG, JPG, JPEG, DOC, DOCX, XLS, XLSX, PDF • Maximum file size: 5 MB per file.';
    expect(screen.getAllByText(defaultRules)).toHaveLength(2);
    expect(document.querySelector('#doc-upload')).toHaveAttribute('accept', uploadAccept('any'));
  });
});
