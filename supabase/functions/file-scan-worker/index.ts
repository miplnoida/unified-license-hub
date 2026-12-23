import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Scheduled worker that checks uploaded files and records the verdict.
// Fail closed: a file is released only by a positive `clean` verdict; storage or
// checker failures leave it unreleased and the job is retried, never marked complete.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';
import { corsHeaders } from 'npm:@supabase/supabase-js@2/cors';
import { requireWorkerInvocationAsync } from '../_shared/workerAuth.ts';
import { BUILT_IN_PROVIDER, inspectFile, sha256Hex, type InspectionResult } from '../_shared/fileInspection.ts';

const JOB = 'file-scan-worker';
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, 'Content-Type': 'application/json' } });

async function externalVerdict(bytes: Uint8Array, mime: string, name: string): Promise<InspectionResult> {
  const url = Deno.env.get('FILE_SCAN_PROVIDER_URL');
  if (!url) throw new Error('The external scanning service is not configured.');
  const key = Deno.env.get('FILE_SCAN_PROVIDER_KEY');
  const response = await fetch(url, {
    method: 'POST',
    headers: {
      'Content-Type': mime || 'application/octet-stream',
      'X-File-Name': name,
      ...(key ? { Authorization: `Bearer ${key}` } : {}),
    },
    body: bytes,
    signal: AbortSignal.timeout(30_000),
  });
  const text = await response.text();
  if (!response.ok) throw new Error(`The scanning service answered ${response.status}.`);
  try {
    const parsed = JSON.parse(text) as { infected?: boolean; verdict?: string; detail?: string };
    if (typeof parsed.infected === 'boolean') {
      return { verdict: parsed.infected ? 'infected' : 'clean', detail: parsed.detail ?? '' };
    }
    if (parsed.verdict && ['clean', 'infected', 'suspicious'].includes(parsed.verdict)) {
      return { verdict: parsed.verdict as InspectionResult['verdict'], detail: parsed.detail ?? '' };
    }
  } catch { /* not JSON: no valid verdict */ }
  throw new Error('The scanning service returned no valid verdict.');
}

Deno.serve(async (req) => {
  { const refusal = await secondFactorRefusal(req); if (refusal) return refusal; }
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  const gate = await requireWorkerInvocationAsync(req, JOB);
  if (!gate.ok) return gate.response;

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
    auth: { persistSession: false },
  });

  const { data: modeRow } = await admin.from('file_scan_settings').select('mode').eq('id', true).maybeSingle();
  const mode = modeRow?.mode === 'external' ? 'external' : 'builtin';
  const providerName = mode === 'external' ? (Deno.env.get('FILE_SCAN_PROVIDER_NAME') ?? 'external-scanner') : BUILT_IN_PROVIDER;

  // One check is claimed at a time and the run stops after 40 seconds, so no claimed check is
  // ever left behind by a run that ends early.
  const started = Date.now();
  const results: Array<{ job: string; outcome: string }> = [];
  while (Date.now() - started < 40_000 && results.length < 60) {
    const { data: jobs, error: claimError } = await admin.rpc('file_scan_claim_jobs', { _limit: 1 });
    if (claimError) return json({ error: 'Could not read the waiting file checks.', processed: results.length }, 500);
    const job = ((jobs ?? []) as Array<{ id: string; file_upload_id: string }>)[0];
    if (!job) break;
    let failure: string | null = null;
    try {
      const { data: row } = await admin.from('file_uploads')
        .select('id, file_path, bucket_name, file_name, mime_type, scan_status')
        .eq('id', job.file_upload_id).maybeSingle();
      if (!row) {
        // The upload record no longer exists: nothing to release, nothing to retry.
        await admin.rpc('file_scan_finish_job', { _job_id: job.id, _ok: true, _error: 'upload record no longer exists' });
        results.push({ job: job.id, outcome: 'gone' });
        continue;
      }
      if (row.scan_status !== 'pending_scan' && row.scan_status !== 'scanning' && row.scan_status !== 'scan_error') {
        await admin.rpc('file_scan_finish_job', { _job_id: job.id, _ok: true, _error: null });
        results.push({ job: job.id, outcome: 'already decided' });
        continue;
      }

      await admin.rpc('file_upload_record_scan', {
        _file_upload_id: row.id, _verdict: 'scanning', _provider: providerName, _detail: null,
      });

      // A storage read that fails is tried three times before the check is recorded as failed.
      let bytes: Uint8Array | null = null;
      for (let attempt = 1; attempt <= 3 && !bytes; attempt++) {
        const { data: blob, error: downloadError } = await admin.storage
          .from(row.bucket_name || 'secure-documents').download(row.file_path);
        if (!downloadError && blob) bytes = new Uint8Array(await blob.arrayBuffer());
        else if (attempt < 3) await new Promise((r) => setTimeout(r, 1500 * attempt));
      }
      if (!bytes) throw new Error('The stored file could not be read.');

      const result = mode === 'external'
        ? await externalVerdict(bytes, row.mime_type ?? '', row.file_name ?? 'upload')
        : inspectFile(bytes, row.mime_type, row.file_name);

      if (result.verdict === 'scan_error') throw new Error(result.detail || 'The file could not be checked.');

      const hash = await sha256Hex(bytes);
      const { error: verdictError } = await admin.rpc('file_upload_record_scan', {
        _file_upload_id: row.id, _verdict: result.verdict, _provider: providerName,
        _detail: `${result.detail} [sha256:${hash}]`.slice(0, 500),
      });
      if (verdictError) throw new Error('The verdict could not be saved.');
      results.push({ job: job.id, outcome: result.verdict });
    } catch (err) {
      failure = (err instanceof Error ? err.message : 'The file could not be checked.').slice(0, 400);
      await admin.rpc('file_upload_record_scan', {
        _file_upload_id: job.file_upload_id, _verdict: 'scan_error', _provider: providerName, _detail: failure,
      });
      results.push({ job: job.id, outcome: 'error' });
    }
    await admin.rpc('file_scan_finish_job', { _job_id: job.id, _ok: failure === null, _error: failure });
  }

  return json({ mode, processed: results.length, results });
});
