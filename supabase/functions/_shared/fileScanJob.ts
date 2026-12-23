// One file check, from claimed job to recorded verdict. Pure TypeScript (no Deno APIs) so the
// same code runs in the worker and in tests.
// Fail closed: only a positive `clean` verdict releases a file. A storage read that fails, a
// checker that fails or an unusable verdict records `scan_error` and leaves the job to be retried.
import type { InspectionResult } from './fileInspection.ts';

// deno-lint-ignore no-explicit-any
type Any = any;

export interface ScanJob { id: string; file_upload_id: string }

export interface ScanDeps {
  providerName: string;
  inspect: (bytes: Uint8Array, mimeType: string, fileName: string) => Promise<InspectionResult> | InspectionResult;
  hash: (bytes: Uint8Array) => Promise<string>;
  /** Pause between storage read attempts; replaced in tests. */
  wait?: (ms: number) => Promise<void>;
  storageAttempts?: number;
}

export interface ScanOutcome { job: string; outcome: string; ok: boolean; error?: string }

export async function runScanJob(admin: Any, job: ScanJob, deps: ScanDeps): Promise<ScanOutcome> {
  const wait = deps.wait ?? ((ms: number) => new Promise<void>((r) => setTimeout(r, ms)));
  const attempts = deps.storageAttempts ?? 3;
  let failure: string | null = null;
  let outcome = 'error';
  try {
    const { data: row } = await admin.from('file_uploads')
      .select('id, file_path, bucket_name, file_name, mime_type, scan_status')
      .eq('id', job.file_upload_id).maybeSingle();
    if (!row) {
      // The upload record no longer exists: nothing to release, nothing to retry.
      await admin.rpc('file_scan_finish_job', { _job_id: job.id, _ok: true, _error: 'upload record no longer exists' });
      return { job: job.id, outcome: 'gone', ok: true };
    }
    if (!['pending_scan', 'scanning', 'scan_error'].includes(row.scan_status)) {
      await admin.rpc('file_scan_finish_job', { _job_id: job.id, _ok: true, _error: null });
      return { job: job.id, outcome: 'already decided', ok: true };
    }

    await admin.rpc('file_upload_record_scan', {
      _file_upload_id: row.id, _verdict: 'scanning', _provider: deps.providerName, _detail: null,
    });

    // A storage read that fails is tried again before the check is recorded as failed.
    let bytes: Uint8Array | null = null;
    for (let attempt = 1; attempt <= attempts && !bytes; attempt++) {
      const { data: blob, error: downloadError } = await admin.storage
        .from(row.bucket_name || 'secure-documents').download(row.file_path);
      if (!downloadError && blob) bytes = new Uint8Array(await blob.arrayBuffer());
      else if (attempt < attempts) await wait(1500 * attempt);
    }
    if (!bytes) throw new Error('The stored file could not be read.');

    const result = await deps.inspect(bytes, row.mime_type ?? '', row.file_name ?? 'upload');
    if (!result || !['clean', 'suspicious', 'infected'].includes(result.verdict)) {
      throw new Error((result && result.detail) || 'The file could not be checked.');
    }

    const hash = await deps.hash(bytes);
    const { error: verdictError } = await admin.rpc('file_upload_record_scan', {
      _file_upload_id: row.id, _verdict: result.verdict, _provider: deps.providerName,
      _detail: `${result.detail} [sha256:${hash}]`.slice(0, 500),
    });
    if (verdictError) throw new Error('The verdict could not be saved.');
    outcome = result.verdict;
  } catch (err) {
    failure = (err instanceof Error ? err.message : 'The file could not be checked.').slice(0, 400);
    await admin.rpc('file_upload_record_scan', {
      _file_upload_id: job.file_upload_id, _verdict: 'scan_error', _provider: deps.providerName, _detail: failure,
    });
  }
  await admin.rpc('file_scan_finish_job', { _job_id: job.id, _ok: failure === null, _error: failure });
  return failure === null ? { job: job.id, outcome, ok: true } : { job: job.id, outcome: 'error', ok: false, error: failure };
}
