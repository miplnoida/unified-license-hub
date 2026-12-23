import { describe, expect, it, vi } from 'vitest';
import { runScanJob } from '../../supabase/functions/_shared/fileScanJob';
import { inspectFile } from '../../supabase/functions/_shared/fileInspection';

const PDF = new TextEncoder().encode('%PDF-1.7\n1 0 obj << /Type /Catalog >> endobj');
const job = { id: 'job-1', file_upload_id: 'file-1' };

function backend(opts: { row?: Record<string, unknown> | null; downloads: Array<Uint8Array | null>; verdictSaveFails?: boolean }) {
  const calls: Array<{ fn: string; args: Record<string, unknown> }> = [];
  const downloads = [...opts.downloads];
  const row = opts.row === undefined
    ? { id: 'file-1', file_path: 'u/dms-ingest/s/a.pdf', bucket_name: 'secure-documents', file_name: 'a.pdf', mime_type: 'application/pdf', scan_status: 'pending_scan' }
    : opts.row;
  return {
    calls,
    verdicts: () => calls.filter((c) => c.fn === 'file_upload_record_scan').map((c) => c.args._verdict),
    finish: () => calls.find((c) => c.fn === 'file_scan_finish_job')?.args,
    rpc: vi.fn(async (fn: string, args: Record<string, unknown>) => {
      calls.push({ fn, args });
      if (opts.verdictSaveFails && fn === 'file_upload_record_scan' && args._verdict === 'clean') return { error: { message: 'down' } };
      return { error: null };
    }),
    from: () => ({ select: () => ({ eq: () => ({ maybeSingle: async () => ({ data: row }) }) }) }),
    storage: { from: () => ({ download: async () => {
      const next = downloads.shift();
      return next ? { data: { arrayBuffer: async () => next.buffer.slice(next.byteOffset, next.byteOffset + next.byteLength) }, error: null }
                  : { data: null, error: { message: 'storage unavailable' } };
    } }) },
  };
}
const deps = { providerName: 'built-in-content-check', inspect: inspectFile, hash: async () => 'abc123', wait: async () => {} };

describe('file check job - provider resilience', () => {
  it('releases a readable, ordinary file and records its fingerprint', async () => {
    const db = backend({ downloads: [PDF] });
    const res = await runScanJob(db, job, deps);
    expect(res).toMatchObject({ ok: true, outcome: 'clean' });
    expect(db.verdicts()).toEqual(['scanning', 'clean']);
    expect(String(db.calls.at(-2)?.args._detail)).toContain('[sha256:abc123]');
    expect(db.finish()).toMatchObject({ _ok: true });
  });

  it('storage outage: three failed reads leave the file unreleased and the job to be retried', async () => {
    const db = backend({ downloads: [null, null, null] });
    const res = await runScanJob(db, job, deps);
    expect(res.ok).toBe(false);
    expect(db.verdicts()).toEqual(['scanning', 'scan_error']);
    expect(db.verdicts()).not.toContain('clean');
    expect(db.finish()).toMatchObject({ _ok: false, _error: 'The stored file could not be read.' });
  });

  it('a storage read that recovers on the third attempt still gets a real verdict', async () => {
    const db = backend({ downloads: [null, null, PDF] });
    expect(await runScanJob(db, job, deps)).toMatchObject({ ok: true, outcome: 'clean' });
  });

  it('checker outage: a failing or silent checker never yields a clean status', async () => {
    for (const inspect of [
      async () => { throw new Error('The scanning service answered 503.'); },
      async () => ({ verdict: 'scan_error' as const, detail: 'no verdict' }),
      async () => undefined as never,
    ]) {
      const db = backend({ downloads: [PDF] });
      const res = await runScanJob(db, job, { ...deps, inspect });
      expect(res.ok).toBe(false);
      expect(db.verdicts()).toEqual(['scanning', 'scan_error']);
      expect(db.finish()).toMatchObject({ _ok: false });
    }
  });

  it('a verdict that cannot be saved counts as a failed check, not a pass', async () => {
    const db = backend({ downloads: [PDF], verdictSaveFails: true });
    const res = await runScanJob(db, job, deps);
    expect(res.ok).toBe(false);
    expect(db.verdicts().at(-1)).toBe('scan_error');
  });

  it('holds back an unsafe file and completes the job', async () => {
    const db = backend({ downloads: [new Uint8Array([0x4d, 0x5a, 0x90, 0, 3, 0])] });
    const res = await runScanJob(db, job, deps);
    expect(res).toMatchObject({ ok: true, outcome: 'infected' });
    expect(db.finish()).toMatchObject({ _ok: true });
  });

  it('never re-decides a file that already has a final verdict, and closes a job whose upload is gone', async () => {
    const decided = backend({ row: { id: 'file-1', scan_status: 'infected' }, downloads: [PDF] });
    expect(await runScanJob(decided, job, deps)).toMatchObject({ outcome: 'already decided' });
    expect(decided.verdicts()).toEqual([]);
    const gone = backend({ row: null, downloads: [] });
    expect(await runScanJob(gone, job, deps)).toMatchObject({ outcome: 'gone' });
    expect(gone.verdicts()).toEqual([]);
  });
});
