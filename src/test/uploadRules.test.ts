import { describe, expect, it } from 'vitest';
import {
  UPLOAD_FORMAT_MESSAGES, acceptUploadFiles, uploadAccept, uploadContentMatches, uploadFileError,
  uploadFormatError, uploadFormatHint, uploadRule,
} from '@/lib/uploadRules';
import { validateFile } from '@/lib/secureFileUpload';

const bytes = (...values: number[]) => new Uint8Array(values);
const text = (value: string) => new TextEncoder().encode(value);
const join = (...parts: Uint8Array[]) => {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let at = 0; for (const p of parts) { out.set(p, at); at += p.length; }
  return out;
};
const PNG = bytes(0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0);
const JPG = bytes(0xff, 0xd8, 0xff, 0xe0, 0, 0);
const PDF = text('%PDF-1.7\n%%EOF');
const OLE = bytes(0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1, 0, 0);
const zip = (folder: string) => join(bytes(0x50, 0x4b, 0x03, 0x04), text(`[Content_Types].xml ${folder}document.xml`));
const MIME: Record<string, string> = {
  png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg', pdf: 'application/pdf', doc: 'application/msword',
  docx: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', xls: 'application/vnd.ms-excel',
  xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', zip: 'application/zip',
  exe: 'application/x-msdownload', mp4: 'video/mp4', gif: 'image/gif',
};
const file = (name: string, content: Uint8Array, type?: string) =>
  new File([content as BlobPart], name, { type: type ?? MIME[name.split('.').pop()!.toLowerCase()] ?? '' });

describe('upload format rule', () => {
  it('accepts a JPG in an image field and refuses a PDF there', async () => {
    expect(await uploadFileError(file('photo.jpg', JPG), 'image')).toBeNull();
    expect(await uploadFileError(file('letter.pdf', PDF), 'image')).toBe('Invalid file format. Please upload a PNG, JPG or JPEG image.');
  });

  it('accepts a DOCX in a document field and refuses a PNG there', async () => {
    expect(await uploadFileError(file('plan.docx', zip('word/')), 'document')).toBeNull();
    expect(await uploadFileError(file('scan.png', PNG), 'document')).toBe('Invalid file format. Please upload a DOC, DOCX, XLS, XLSX or PDF document.');
  });

  it('accepts JPG and PDF where the field does not say what it expects', async () => {
    expect(await uploadFileError(file('photo.jpg', JPG), 'any')).toBeNull();
    expect(await uploadFileError(file('letter.pdf', PDF))).toBeNull();
  });

  it('accepts every listed format with matching content', async () => {
    const samples: Array<[string, Uint8Array]> = [
      ['a.png', PNG], ['a.jpg', JPG], ['a.jpeg', JPG], ['a.pdf', PDF], ['a.doc', OLE], ['a.xls', OLE],
      ['a.docx', zip('word/')], ['a.xlsx', zip('xl/')],
    ];
    for (const [name, content] of samples) expect(await uploadFileError(file(name, content), 'any'), name).toBeNull();
  });

  it.each(['bundle.zip', 'setup.exe', 'clip.mp4', 'anim.gif', 'notes.txt', 'data.csv', 'pic.webp', 'noextension'])(
    'refuses %s', async (name) => {
      expect(await uploadFileError(file(name, PNG), 'any'))
        .toBe('Invalid file format. Please upload a PNG, JPG, JPEG, DOC, DOCX, XLS, XLSX or PDF file.');
    });

  it('accepts uppercase extensions', async () => {
    expect(await uploadFileError(file('PHOTO.JPG', JPG), 'image')).toBeNull();
    expect(await uploadFileError(file('LETTER.PDF', PDF), 'document')).toBeNull();
    expect(await uploadFileError(file('LETTER.PDF', PDF), 'image')).toBe(UPLOAD_FORMAT_MESSAGES.image);
  });

  it('refuses a file whose content does not match its extension', async () => {
    expect(await uploadContentMatches(file('really-a-program.pdf', bytes(0x4d, 0x5a, 0x90, 0)))).toBe(false);
    expect(await uploadFileError(file('really-a-zip.jpg', zip('word/'), 'image/jpeg'), 'image')).toBe(UPLOAD_FORMAT_MESSAGES.image);
    expect(await uploadFileError(file('really-a-sheet.docx', zip('xl/')), 'document')).toBe(UPLOAD_FORMAT_MESSAGES.document);
    expect(await uploadFileError(file('plain-archive.xlsx', bytes(0x50, 0x4b, 0x03, 0x04, 1, 2, 3)), 'document')).toBe(UPLOAD_FORMAT_MESSAGES.document);
  });

  it('refuses a permitted extension reported as another type', () => {
    expect(uploadFormatError({ name: 'photo.jpg', type: 'application/pdf' }, 'any')).toBe(UPLOAD_FORMAT_MESSAGES.any);
    expect(uploadFormatError({ name: 'sheet.xls', type: '' }, 'document')).toBeNull();
  });

  it('narrows a field to what the designer ticked and drops formats no longer accepted', () => {
    expect(uploadRule(null, ['.pdf'])).toEqual({ kind: 'document', extensions: ['.pdf'] });
    expect(uploadRule(null, ['.jpg,.jpeg', '.png'])).toEqual({ kind: 'image', extensions: ['.png', '.jpg', '.jpeg'] });
    expect(uploadRule(null, ['.pdf', '.jpg', '.png', '.zip,.rar', '.csv'])).toEqual({ kind: 'any', extensions: ['.png', '.jpg', '.jpeg', '.pdf'] });
    expect(uploadRule(null, ['.zip', '.txt']).extensions).toHaveLength(8);
    expect(uploadRule(null, undefined).kind).toBe('any');
    expect(uploadRule('image', ['.pdf']).extensions).toEqual(['.png', '.jpg', '.jpeg']);
    expect(uploadRule(null, ['image/jpeg', 'application/pdf']).extensions).toEqual(['.jpg', '.jpeg', '.pdf']);
  });

  it('restricts the picker and states the formats', () => {
    expect(uploadAccept('image')).toBe('.png,.jpg,.jpeg,image/png,image/jpeg');
    expect(uploadAccept('document')).not.toContain('.png');
    expect(uploadFormatHint('image')).toBe('Allowed formats: PNG, JPG, JPEG');
    expect(uploadFormatHint('any')).toBe('Allowed formats: PNG, JPG, JPEG, DOC, DOCX, XLS, XLSX, PDF');
  });

  it('keeps only the accepted files of a mixed choice', async () => {
    const good = file('photo.jpg', JPG);
    expect(await acceptUploadFiles([good, file('bundle.zip', PNG)], 'any', 'test-field')).toEqual([good]);
  });

  it('keeps the existing size limit in the shared transport check', () => {
    expect(validateFile(file('photo.jpg', JPG)).valid).toBe(true);
    expect(validateFile(file('notes.txt', PNG, 'text/plain')).error).toBe(UPLOAD_FORMAT_MESSAGES.any);
    const big = file('big.pdf', PDF); Object.defineProperty(big, 'size', { value: 21 * 1024 * 1024 });
    expect(validateFile(big).error).toBe('File exceeds maximum size of 20MB');
  });
});
