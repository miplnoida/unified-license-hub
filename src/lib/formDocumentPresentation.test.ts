import { describe, expect, it } from 'vitest';
import { formDocumentKind } from './formDocumentPresentation';

describe('form document presentation', () => {
  it.each(['doc', 'docx', 'xls', 'xlsx'])('offers download, not preview, for %s files', (extension) => {
    expect(formDocumentKind({ name: `officers.${extension}`, type: 'application/octet-stream' })).toBe('download');
  });
  it('keeps Excel download-only even if stored MIME metadata says PDF', () => {
    expect(formDocumentKind({ name: 'governance.xlsx', type: 'application/pdf' })).toBe('download');
  });
  it('previews PDFs with missing MIME metadata', () => {
    expect(formDocumentKind({ name: 'governance.PDF', type: '' })).toBe('pdf');
  });
  it.each(['png', 'jpg', 'jpeg', 'webp'])('previews %s images', (extension) => {
    expect(formDocumentKind({ name: `officers.${extension}`, type: '' })).toBe('image');
  });
  it('never previews uploaded HTML or SVG', () => {
    expect(formDocumentKind({ name: 'officers.html', type: 'text/html' })).toBe('download');
    expect(formDocumentKind({ name: 'officers.svg', type: 'image/svg+xml' })).toBe('download');
  });
});