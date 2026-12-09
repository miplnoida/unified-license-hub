import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';
import { corsHeaders } from 'npm:@supabase/supabase-js@2/cors';
import { requireWorkerOrPrudentialUser } from "../_shared/prudentialSweepAuth.ts";

// Recomputes prudential early warnings by re-reading the v_prudential_early_warnings
// view and dispatching notifications for critical level rows. Safe to invoke
// repeatedly (idempotent — dedupes on today's licensee+ratio+level combination).
Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });

  const __workerGate = await requireWorkerOrPrudentialUser(req, 'evaluate-prudential-early-warnings');
  if (!__workerGate.ok) return __workerGate.response!;
  const supa = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  );

  // Feed log row — updated at the end with the outcome for dashboard visibility.
  const { data: logRow } = await supa.from('prudential_data_feed_logs').insert({
    source: 'evaluate-prudential-early-warnings',
    feed_type: 'early_warning_sweep',
    status: 'started',
    started_at: new Date().toISOString(),
  }).select().single();
  const logId: string | null = (logRow as any)?.id ?? null;

  try {
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    // PRU-20: early warnings come from the canonical engine's alert store (prudential_ewi_alerts), not the
    // retired ratio store. Each critical alert is announced once per detection run (idempotent enqueue), and
    // only successful enqueues are counted.
    const since = new Date(Date.now() - 2 * 24 * 3600 * 1000).toISOString();
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const { data: warnings, error } = await (supa.from('prudential_ewi_alerts') as any)
      .select('id, entity_id, rule_code, metric_key, severity, period_end, detection_run_id, evidence, updated_at')
      .eq('detection_source', 'CANONICAL_ENGINE')
      .gte('updated_at', since);
    if (error) throw error;

    const criticalRows = (warnings ?? []).filter((w: any) => ['critical', 'high'].includes(String(w.severity).toLowerCase()));
    let notified = 0;
    let failedSends = 0;

    for (const w of criticalRows) {
      const { error: enqErr } = await supa.rpc('notification_enqueue_event', {
        _event_key: 'prudential.early_warning',
        _entity_type: 'licensee',
        _entity_id: w.entity_id,
        _payload: {
          licensee_id: w.entity_id,
          rule_code: w.rule_code,
          ratio_key: w.metric_key,
          period_end: w.period_end,
          evidence: w.evidence,
        },
        _idempotency_suffix: 'ewi:' + w.id + ':' + (w.detection_run_id ?? 'none'),
      });
      if (enqErr) failedSends++; else notified++;
    }

    if (logId) {
      await supa.from('prudential_data_feed_logs').update({
        status: failedSends > 0 ? 'failed' : 'success',
        row_count: (warnings ?? []).length,
        completed_at: new Date().toISOString(),
        metadata: { critical: criticalRows.length, notifications_enqueued: notified, notifications_failed: failedSends },
      }).eq('id', logId);
    }

    return new Response(JSON.stringify({
      ok: true,
      total_warnings: (warnings ?? []).length,
      critical: criticalRows.length,
      notifications_enqueued: notified,
      notifications_failed: failedSends,
    }), { headers: { ...corsHeaders, 'Content-Type': 'application/json' } });
  } catch (e) {
    const message = (e as Error).message;
    if (logId) {
      await supa.from('prudential_data_feed_logs').update({
        status: 'failed', error: message,
        completed_at: new Date().toISOString(),
      }).eq('id', logId);
    }
    return new Response(JSON.stringify({ ok: false, error: message }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200,
    });
  }
});
