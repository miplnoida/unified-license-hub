import { describe, expect, it } from 'vitest';
import {
  canPreviewFile, downloadFileName, fileReviewKind, isOfficeDownloadOnly, OFFICE_DOWNLOAD_HINT, previewMimeType,
} from './fileReview';

describe('file review rule', () => {
  it.each(['doc', 'docx', 'docm', 'xls', 'xlsx', 'xlsm', 'xlsb'])('Word and Excel .%s is download only', (ext) => {
    for (const name of [`board-minutes.${ext}`, `BOARD-MINUTES.${ext.toUpperCase()}`]) {
      expect(isOfficeDownloadOnly({ name })).toBe(true);
      expect(canPreviewFile({ name })).toBe(false);
    }
  });
  it('uses the exact note for Word and Excel files', () => {
    expect(OFFICE_DOWNLOAD_HINT).toBe('Download to review this file.');
  });
  it.each([
    ['licence.pdf', 'pdf'], ['LICENCE.PDF', 'pdf'], ['photo.JPG', 'image'], ['photo.jpeg', 'image'],
    ['logo.png', 'image'], ['scan.webp', 'image'], ['notes.txt', 'text'], ['ledger.CSV', 'text'],
  ])('every other accepted type can be previewed and downloaded: %s', (name, kind) => {
    expect(fileReviewKind({ name })).toBe(kind);
    expect(canPreviewFile({ name })).toBe(true);
    expect(isOfficeDownloadOnly({ name })).toBe(false);
  });
  it('keeps Word and Excel download only even when saved metadata claims another type', () => {
    expect(canPreviewFile({ name: 'governance.xlsx', type: 'application/pdf' })).toBe(false);
    expect(isOfficeDownloadOnly({ name: 'governance.DOCX', type: 'image/png' })).toBe(true);
  });
  it('handles older uploads with no type metadata', () => {
    expect(fileReviewKind({ name: 'statement.pdf', type: null })).toBe('pdf');
    expect(fileReviewKind({ name: 'statement.xls', type: '' })).toBe('office');
    expect(fileReviewKind({ name: 'statement.pdf', type: 'application/octet-stream' })).toBe('pdf');
  });
  it('falls back to the storage path, then the saved type, when the title has no extension', () => {
    expect(fileReviewKind({ name: 'Board resolution', path: 'apps/1/1700-board.DOCX' })).toBe('office');
    expect(fileReviewKind({ name: 'Board resolution', path: 'apps/1/1700-board.pdf?token=1' })).toBe('pdf');
    expect(fileReviewKind({ name: 'Board resolution', type: 'application/vnd.ms-excel.sheet.macroEnabled.12' })).toBe('office');
    expect(fileReviewKind({ name: 'Board resolution', type: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' })).toBe('office');
    expect(fileReviewKind({ name: 'Board resolution', type: 'image/jpeg' })).toBe('image');
    expect(fileReviewKind({ name: 'upload.bin', type: 'application/pdf' })).toBe('pdf');
  });
  it('never previews files a browser could run or cannot show', () => {
    for (const file of [
      { name: 'page.html', type: 'text/html' }, { name: 'drawing.svg', type: 'image/svg+xml' },
      { name: 'bundle.zip' }, { name: 'unknown' }, { name: 'report.pdf.exe', type: 'application/pdf' },
    ]) {
      expect(canPreviewFile(file)).toBe(false);
      expect(isOfficeDownloadOnly(file)).toBe(false);
    }
  });
  it('previews with a type taken from the extension, never the upload’s own claim', () => {
    expect(previewMimeType({ name: 'scan.PNG', type: 'text/html' })).toBe('image/png');
    expect(previewMimeType({ name: 'ledger.csv' })).toBe('text/csv');
    expect(previewMimeType({ name: 'minutes.docx' })).toBeUndefined();
  });
  it('downloads under the original name and restores a missing extension from the stored path', () => {
    expect(downloadFileName({ name: 'Minutes Q3.DOCX', path: 'a/123-minutes_q3.docx' })).toBe('Minutes Q3.DOCX');
    expect(downloadFileName({ name: 'Board resolution', path: 'a/1700-board.pdf' })).toBe('Board resolution.pdf');
    expect(downloadFileName({ name: '', path: 'a/1700-board.xlsx' })).toBe('1700-board.xlsx');
  });
});
