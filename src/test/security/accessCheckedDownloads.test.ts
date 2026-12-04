import { describe, it, expect, vi, beforeEach } from 'vitest';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';

const download = vi.fn();
const invoke = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    storage: { from: () => ({ download: (...a: unknown[]) => download(...a) }) },
    functions: { invoke: (...a: unknown[]) => invoke(...a) },
  },
}));

import { accessCheckedFileUrl, accessCheckedFunctionFile } from '@/lib/accessCheckedFile';

function sourceFiles(dir: string, out: string[] = []): string[] {
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    if (statSync(full).isDirectory()) { if (name !== 'test' && name !== 'integrations') sourceFiles(full, out); }
    else if (/\.tsx?$/.test(name)) out.push(full);
  }
  return out;
}

describe('file downloads are access-checked on every request', () => {
  const created: Blob[] = [];
  beforeEach(() => {
    download.mockReset(); invoke.mockReset(); created.length = 0;
    (URL as unknown as { createObjectURL: (b: Blob) => string }).createObjectURL = (b: Blob) => { created.push(b); return 'blob:local'; };
    (URL as unknown as { revokeObjectURL: () => void }).revokeObjectURL = () => {};
  });

  it('no screen hands out a signed storage link', () => {
    const offenders = sourceFiles('src').filter((f) => readFileSync(f, 'utf8').includes('createSignedUrl'));
    expect(offenders).toEqual([]);
  });

  it('a revoked permission stops the download: the refusal is returned and no address is created', async () => {
    download.mockResolvedValue({ data: null, error: { message: 'Object not found' } });
    const res = await accessCheckedFileUrl('secure-documents', 'a/b.pdf');
    expect(res.data).toBeNull();
    expect(res.error?.message).toBe('Object not found');
    expect(created).toHaveLength(0);
  });

  it('each open asks the server again', async () => {
    download.mockResolvedValue({ data: new Blob(['x'], { type: 'application/pdf' }), error: null });
    await accessCheckedFileUrl('secure-documents', 'a/b.pdf');
    await accessCheckedFileUrl('secure-documents', 'a/b.pdf');
    expect(download).toHaveBeenCalledTimes(2);
  });

  it('an uploaded page or drawing is never displayed as part of the site', async () => {
    download.mockResolvedValue({ data: new Blob(['<script>1</script>'], { type: 'text/html' }), error: null });
    await accessCheckedFileUrl('documents', 'a/evil.html');
    download.mockResolvedValue({ data: new Blob(['<svg/>'], { type: 'image/svg+xml' }), error: null });
    await accessCheckedFileUrl('documents', 'a/evil.svg');
    expect(created.map((b) => b.type)).toEqual(['application/octet-stream', 'application/octet-stream']);
  });

  it('a backend refusal is reported, not treated as a file', async () => {
    invoke.mockResolvedValue({ data: { error: 'Forbidden' }, error: null });
    const res = await accessCheckedFunctionFile('audit-export', { action: 'download_url', file_path: 'x/y.csv' }, 'y.csv');
    expect(res.url).toBeNull();
    expect(res.error).toBe('Forbidden');
    expect(invoke).toHaveBeenCalledWith('audit-export', { body: { action: 'download_url', file_path: 'x/y.csv', deliver: 'file' } });
  });
});
