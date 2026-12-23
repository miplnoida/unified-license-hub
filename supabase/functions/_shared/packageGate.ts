// Scheduled work of a switched-off module does not run.
// The answer comes from the database rule `package_job_enabled` (job -> module -> active package);
// an unreadable answer is treated as "off" for a listed job, so a job never runs by accident.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';

const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-worker-token, x-internal-service-key',
  'Content-Type': 'application/json',
};

/** Returns a ready response when the job's module is switched off, otherwise null. */
export async function packageJobRefusal(jobKey: string): Promise<Response | null> {
  let enabled = false;
  try {
    const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
      auth: { persistSession: false },
    });
    const { data, error } = await admin.rpc('package_job_enabled', { _job: jobKey });
    enabled = !error && data === true;
  } catch {
    enabled = false;
  }
  if (enabled) return null;
  console.log(`[${jobKey}] skipped: module switched off`);
  return new Response(
    JSON.stringify({ skipped: true, reason: 'module_switched_off', message: 'This module is switched off, so the job did not run.' }),
    { status: 200, headers },
  );
}
