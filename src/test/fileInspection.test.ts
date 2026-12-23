import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { inspectFile, zipEntryNames } from '../../supabase/functions/_shared/fileInspection';

const enc = (s: string) => new TextEncoder().encode(s);
const PDF = 'application/pdf';
const DOCX = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
const XLSX = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/** Minimal stored (uncompressed) ZIP with the given entry names. */
function zip(names: string[]): Uint8Array {
  const parts: number[] = []; const central: number[] = [];
  const u16 = (n: number) => [n & 255, (n >> 8) & 255];
  const u32 = (n: number) => [n & 255, (n >> 8) & 255, (n >> 16) & 255, (n >> 24) & 255];
  for (const name of names) {
    const nb = [...enc(name)]; const offset = parts.length;
    parts.push(...u32(0x04034b50), ...u16(20), ...u16(0), ...u16(0), ...u16(0), ...u16(0), ...u32(0), ...u32(0), ...u32(0), ...u16(nb.length), ...u16(0), ...nb);
    central.push(...u32(0x02014b50), ...u16(20), ...u16(20), ...u16(0), ...u16(0), ...u16(0), ...u16(0), ...u32(0), ...u32(0), ...u32(0),
      ...u16(nb.length), ...u16(0), ...u16(0), ...u16(0), ...u16(0), ...u32(0), ...u32(offset), ...nb);
  }
  const start = parts.length;
  return new Uint8Array([...parts, ...central, ...u32(0x06054b50), ...u16(0), ...u16(0), ...u16(names.length), ...u16(names.length), ...u32(central.length), ...u32(start), ...u16(0)]);
}

describe('built-in file check', () => {
  it('releases an ordinary PDF, Word document, spreadsheet, image and text file', () => {
    expect(inspectFile(enc('%PDF-1.7\n1 0 obj << /Type /Catalog >> endobj'), PDF, 'statements.pdf').verdict).toBe('clean');
    expect(inspectFile(zip(['[Content_Types].xml', 'word/document.xml']), DOCX, 'minutes.docx').verdict).toBe('clean');
    expect(inspectFile(zip(['[Content_Types].xml', 'xl/workbook.xml']), XLSX, 'accounts.xlsx').verdict).toBe('clean');
    expect(inspectFile(new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1, 2, 3]), 'image/png', 'photo.PNG').verdict).toBe('clean');
    expect(inspectFile(enc('name,amount\nrent,1200'), 'text/csv', 'ledger.csv').verdict).toBe('clean');
  });

  it('quarantines a program whatever it is called', () => {
    expect(inspectFile(new Uint8Array([0x4d, 0x5a, 0x90, 0, 0, 0]), PDF, 'statement.pdf').verdict).toBe('infected');
    expect(inspectFile(enc('#!/bin/sh\nrm -rf /'), 'text/plain', 'notes.txt').verdict).toBe('infected');
    expect(inspectFile(enc('X5O!P%@AP[4\\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'), 'text/plain', 'a.txt').verdict).toBe('infected');
  });

  it('holds back macros, scripts and embedded programs', () => {
    expect(inspectFile(zip(['[Content_Types].xml', 'word/document.xml', 'word/vbaProject.bin']), DOCX, 'm.docx').verdict).toBe('suspicious');
    expect(inspectFile(zip(['[Content_Types].xml', 'xl/workbook.xml', 'xl/embeddings/tool.exe']), XLSX, 'm.xlsx').verdict).toBe('suspicious');
    expect(inspectFile(enc('%PDF-1.7\n<< /OpenAction << /S /JavaScript /JS (app.alert(1)) >> >>'), PDF, 'p.pdf').verdict).toBe('suspicious');
    expect(inspectFile(enc('hello <SCRIPT>alert(1)</script>'), 'text/plain', 'n.txt').verdict).toBe('suspicious');
  });

  it('holds back a file whose content or name does not match its claimed type', () => {
    expect(inspectFile(enc('just some words'), PDF, 'statement.pdf').verdict).toBe('suspicious');
    expect(inspectFile(enc('%PDF-1.7'), PDF, 'statement.docx').verdict).toBe('suspicious');
    expect(inspectFile(zip(['[Content_Types].xml', 'xl/workbook.xml']), DOCX, 'a.docx').verdict).toBe('suspicious');
    expect(inspectFile(new Uint8Array(0), PDF, 'empty.pdf').verdict).toBe('suspicious');
  });

  it('accepts a harmless PDF attachment and holds back a program attachment', () => {
    const base = '%PDF-1.7\n<< /Type /Catalog /Names << /EmbeddedFiles << /Names [(Content Credentials) 11 0 R] >> >> >>\n<< /Type /Filespec /F (%NAME%) /EF << /F 12 0 R >> >> /Type /EmbeddedFile';
    expect(inspectFile(enc(base.replace('%NAME%', 'manifest.c2pa')), PDF, 'chart.pdf').verdict).toBe('clean');
    expect(inspectFile(enc(base.replace('%NAME%', 'invoice.exe')), PDF, 'chart.pdf').verdict).toBe('suspicious');
    expect(inspectFile(enc('%PDF-1.7 /Type /EmbeddedFile stream'), PDF, 'chart.pdf').verdict).toBe('suspicious');
  });

  it('never releases a type it cannot judge', () => {
    expect(inspectFile(enc('PK'), 'application/zip', 'bundle.zip').verdict).toBe('scan_error');
    expect(inspectFile(enc('abc'), null, 'file').verdict).toBe('scan_error');
  });

  it('reads archive entry names and refuses a broken archive', () => {
    expect(zipEntryNames(zip(['a.txt', 'b/c.xml']))).toEqual(['a.txt', 'b/c.xml']);
    expect(zipEntryNames(enc('not an archive at all, far too short'))).toBeNull();
  });

  it('the worker releases only on a positive verdict and records failures as errors', () => {
    const src = readFileSync('supabase/functions/file-scan-worker/index.ts', 'utf8');
    expect(src).toContain("if (result.verdict === 'scan_error') throw");
    expect(src).toContain("_verdict: 'scan_error'");
    expect(src).toContain('requireWorkerInvocationAsync');
  });
});
