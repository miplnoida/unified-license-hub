import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';
import { corsHeaders } from 'npm:@supabase/supabase-js@2/cors';
import { requireWorkerOrPrudentialUser } from "../_shared/prudentialSweepAuth.ts";
import { rowsForPerson } from "../_shared/manualRunScope.ts";

// Announces open critical early-warning alerts from the alert register
// (`prudential_ewi_alerts`). The retired ratio store is not read.
//
// Each alert is announced once per detection run: after a confirmed send the
// alert's `announced_run_key` is set to that run, and a later call for the same
// alert and run sends nothing. A notice is counted only when the notification
// queue confirms it accepted it; a refused one is counted separately and makes
// the feed log "failed". Delivery itself is done by the notification dispatcher.
const PAGE_SIZE = 500;
// The configured early-warning event (the one that has templates and recipients).
const EVENT_KEY = 'prudential.early_warning_triggered';

// Run the alert belongs to; alerts without a run (legacy evaluator) use their execution time.
function runKey(a: { detection_run_id: string | null; executed_at: string | null }): string {
  return a.detection_run_id ? `run:${a.detection_run_id}` : `at:${a.executed_at ?? ''}`;
}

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

  const summary = {
    total_warnings: 0,
    critical: 0,
    already_announced: 0,
    notifications_dispatched: 0,
    notifications_failed: 0,
    errors: [] as Array<{ alert_id: string; error: string }>,
  };

  try {
    const { count: openCount, error: countErr } = await supa.from('prudential_ewi_alerts')
      .select('id', { count: 'exact', head: true }).eq('status', 'open');
    if (countErr) throw countErr;
    summary.total_warnings = openCount ?? 0;

    // Open critical alerts, paged in a fixed order.
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    let critical: any[] = [];
    let cursor: string | null = null;
    for (;;) {
      let q = supa.from('prudential_ewi_alerts')
        .select('id, entity_id, rule_code, metric_key, severity, period_end, evidence, executed_at, detection_run_id, announced_run_key')
        .eq('status', 'open').eq('severity', 'critical')
        .order('id', { ascending: true }).limit(PAGE_SIZE);
      if (cursor) q = q.gt('id', cursor);
      const { data, error } = await q;
      if (error) throw error;
      const rows = data ?? [];
      critical.push(...rows);
      if (rows.length < PAGE_SIZE) break;
      cursor = rows[rows.length - 1].id;
    }
    critical = await rowsForPerson(supa, __workerGate.actorId, critical, 'can_read_prudential_entity', (a) => a.entity_id ? { _entity_id: a.entity_id } : null);
    summary.critical = critical.length;

    // Institution names and regulators for the notice.
    const entityIds = [...new Set(critical.map((a) => a.entity_id as string))];
    const entities = new Map<string, { name: string | null; regulator_id: string | null }>();
    for (let i = 0; i < entityIds.length; i += 200) {
      const { data, error } = await supa.from('licensees')
        .select('id, name, sectors(regulator_id)').in('id', entityIds.slice(i, i + 200));
      if (error) throw error;
      for (const l of (data as any[]) ?? []) {
        entities.set(l.id, { name: l.name ?? null, regulator_id: l.sectors?.regulator_id ?? null });
      }
    }

    for (const a of critical) {
      const key = runKey(a);
      if (a.announced_run_key === key) { summary.already_announced += 1; continue; }
      try {
        const ent = entities.get(a.entity_id);
        const payload = {
          entity_id: a.entity_id,
          entity_name: ent?.name ?? null,
          metric_key: a.metric_key,
          indicator_name: a.rule_code,
          threshold: a.evidence?.breach_value ?? null,
          level: 'critical',
          severity: a.severity,
          value: a.evidence?.value ?? a.evidence?.current ?? null,
          licensee_id: a.entity_id,
          licensee_name: ent?.name ?? null,
          ratio_key: a.metric_key,
          current_value: a.evidence?.value ?? a.evidence?.current ?? null,
          delta_pct: a.evidence?.adverse_change_pct ?? null,
          breach_count: a.evidence?.breach_periods ?? null,
          regulator_id: ent?.regulator_id ?? null,
          alert_id: a.id,
          rule_code: a.rule_code,
          period_end: a.period_end,
          detection_run_id: a.detection_run_id,
        };
        // Standard notification queue (the same channel the breach notice uses). Its
        // idempotency key makes a second request for the same alert and run a no-op.
        const suffix = `${a.id}:${key}`;
        const { data: queuedId, error: sendErr } = await supa.rpc('notification_enqueue_event', {
          _event_key: EVENT_KEY, _entity_type: 'licensee', _entity_id: a.entity_id,
          _payload: payload, _idempotency_suffix: suffix,
        });
        if (sendErr) throw sendErr;
        if (!queuedId) {
          // No id: either this alert and run were already queued, or the queue refused it.
          const idem = [EVENT_KEY, 'licensee', a.entity_id, suffix, '-'].join('#');
          const { data: existing, error: exErr } = await supa.from('notification_event_queue')
            .select('id').eq('idempotency_key', idem).maybeSingle();
          if (exErr) throw exErr;
          if (!existing) throw new Error('the notification queue did not accept the notice');
          await supa.from('prudential_ewi_alerts').update({ announced_run_key: key }).eq('id', a.id);
          summary.already_announced += 1;
          continue;
        }
        // Mark only after the queue accepted the notice, so a refused one is retried next time.
        const { error: markErr } = await supa.from('prudential_ewi_alerts')
          .update({ announced_run_key: key }).eq('id', a.id);
        if (markErr) throw new Error(`queued, but the announcement marker was not saved: ${markErr.message}`);
        summary.notifications_dispatched += 1;
      } catch (e) {
        summary.notifications_failed += 1;
        const msg = e instanceof Error ? e.message : (e as any)?.message ?? JSON.stringify(e);
        if (summary.errors.length < 100) summary.errors.push({ alert_id: a.id, error: msg });
      }
    }

    const anyFailure = summary.notifications_failed > 0;
    const failureMessage = anyFailure ? `${summary.notifications_failed} notice(s) were not accepted by the notification queue` : null;

    if (logId) {
      await supa.from('prudential_data_feed_logs').update({
        status: anyFailure ? 'failed' : 'success',
        error: failureMessage,
        row_count: summary.total_warnings,
        completed_at: new Date().toISOString(),
        metadata: summary,
      }).eq('id', logId);
    }

    return new Response(JSON.stringify({ ok: !anyFailure, error: failureMessage ?? undefined, ...summary }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' } });
  } catch (e) {
    const message = e instanceof Error ? e.message : (e as any)?.message ?? String(e);
    if (logId) {
      await supa.from('prudential_data_feed_logs').update({
        status: 'failed', error: message,
        completed_at: new Date().toISOString(),
        metadata: summary,
      }).eq('id', logId);
    }
    return new Response(JSON.stringify({ ok: false, error: message, ...summary }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200,
    });
  }
});
