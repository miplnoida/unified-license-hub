import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Scheduled worker that checks uploaded files and records the verdict.
// Fail closed: a file is released only by a positive `clean` verdict; storage or
// checker failures leave it unreleased and the job is retried, never marked complete.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';
import { corsHeaders } from 'npm:@supabase/supabase-js@2/cors';
import { requireWorkerInvocationAsync } from '../_shared/workerAuth.ts';
import { BUILT_IN_PROVIDER, inspectFile, sha256Hex, type InspectionResult } from '../_shared/fileInspection.ts';
import { runScanJob } from '../_shared/fileScanJob.ts';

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
    const done = await runScanJob(admin, job, {
      providerName,
      inspect: (bytes, mime, name) => mode === 'external' ? externalVerdict(bytes, mime, name) : inspectFile(bytes, mime, name),
      hash: sha256Hex,
    });
    results.push({ job: done.job, outcome: done.outcome });
  }

  return json({ mode, processed: results.length, results });
});
