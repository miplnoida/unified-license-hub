import { act, renderHook } from '@testing-library/react';
import { beforeEach, describe, expect, it } from 'vitest';
import { useRegistrationForm, type DocumentMeta } from '@/hooks/useRegistrationForm';

const certificate: DocumentMeta = {
  id: 'certificate-1',
  name: 'certificate.pdf',
  size: 1200,
  type: 'application/pdf',
  path: 'registrations/test/certificate.pdf',
  label: 'Certificate of Incorporation',
};

describe('required registration documents', () => {
  beforeEach(() => {
    sessionStorage.clear();
  });

  it('returns an inline field error for each missing required document', () => {
    const { result } = renderHook(() => useRegistrationForm({ updateMode: true }));
    let valid = true;

    act(() => {
      valid = result.current.validateDocuments([
        { label: 'Certificate of Incorporation' },
        { label: 'Tax Identification Certificate' },
      ]);
    });

    expect(valid).toBe(false);
    expect(result.current.errors).toEqual({
      'document.certificate_of_incorporation': 'Certificate of Incorporation is required',
      'document.tax_identification_certificate': 'Tax Identification Certificate is required',
    });
  });

  it('clears only the uploaded document error and allows Next when all required files exist', () => {
    const { result } = renderHook(() => useRegistrationForm({ updateMode: true }));
    const requiredTypes = [
      { label: 'Certificate of Incorporation' },
      { label: 'Tax Identification Certificate' },
    ];

    act(() => {
      result.current.validateDocuments(requiredTypes);
      result.current.addDocument(certificate);
    });

    expect(result.current.errors).toEqual({
      'document.tax_identification_certificate': 'Tax Identification Certificate is required',
    });

    let valid = false;
    act(() => {
      valid = result.current.validateDocuments([{ label: certificate.label }]);
    });

    expect(valid).toBe(true);
    expect(result.current.errors).toEqual({});
  });
});
