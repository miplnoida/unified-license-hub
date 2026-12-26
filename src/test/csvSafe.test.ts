import { describe, it, expect } from 'vitest';
import { csvSafeText } from '@/lib/csvSafe';
import { escapeCsv } from '@/lib/applicationsExport';

describe('spreadsheet exports never carry a runnable formula', () => {
  it('writes text that starts with a formula character as text', () => {
    expect(csvSafeText('=HYPERLINK("http://x","y")')).toBe(`'=HYPERLINK("http://x","y")`);
    expect(csvSafeText('+1+1')).toBe(`'+1+1`);
    expect(csvSafeText('-2+3')).toBe(`'-2+3`);
    expect(csvSafeText('@SUM(A1)')).toBe(`'@SUM(A1)`);
    expect(csvSafeText('\t=1')).toBe(`'\t=1`);
  });

  it('leaves ordinary text and plain numbers unchanged', () => {
    expect(csvSafeText('Meridian Trust Bank')).toBe('Meridian Trust Bank');
    expect(csvSafeText('-125.50')).toBe('-125.50');
    expect(csvSafeText('+44')).toBe('+44');
    expect(csvSafeText('')).toBe('');
  });

  it('applies to the applications export', () => {
    expect(escapeCsv('=cmd|x')).toBe(`'=cmd|x`);
    expect(escapeCsv('=A1,"B"')).toBe(`"'=A1,""B"""`);
  });
});

describe('every screen that downloads a spreadsheet file uses the formula-safe writer', () => {
  // Files that mention the CSV type only to accept uploads or to offer a fixed, record-free template.
  const NOT_AN_EXPORT_OF_RECORDS = new Set([
    'src/lib/secureFileUpload.ts',
    'src/lib/fileValidation.ts',
    'src/pages/admin/BulkIntake.tsx',
    'src/pages/complaints/BulkIntake.tsx',
    // Serves stored files unchanged after an access check; names the type only in its file-type table.
    'src/lib/accessCheckedFile.ts',
    // Describes saved-file MIME types and names; never generates a spreadsheet export.
    'src/lib/fileReview.ts',
  ]);
  const SAFE_WRITER = /csvSafeText|sanitizeCsvValue|escapeCsv|inventoryCsv|applicationsExport/;
  const sources = import.meta.glob('/src/**/*.{ts,tsx}', { query: '?raw', import: 'default', eager: true }) as Record<string, string>;

  it('finds no export that writes record text unprotected', () => {
    const fileReview = sources['/src/lib/fileReview.ts'];
    expect(fileReview).toBeDefined();
    expect(fileReview).not.toMatch(/new Blob|createObjectURL|writeFile|saveAs/);
    const unprotected = Object.entries(sources)
      .map(([path, text]) => [path.replace(/^\//, ''), text] as const)
      .filter(([path]) => !/\.(test|spec)\.tsx?$/.test(path) && !NOT_AN_EXPORT_OF_RECORDS.has(path))
      .filter(([, text]) => text.includes('text/csv') && !SAFE_WRITER.test(text))
      .map(([path]) => path);
    expect(unprotected).toEqual([]);
  });
});
