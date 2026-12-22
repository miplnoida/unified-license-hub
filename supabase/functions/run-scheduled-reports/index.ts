import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Scheduled report runner.
//
// Scope rule: a scheduled report is ONLY ever generated with its owner's own
// signed-in access. The full-rights client never reads report data here; it is
// used for bookkeeping (status, logs, notices) only.
//
//   * Hourly job (single-use worker token): for every due, active schedule it
//     re-checks that the owner may still hold it. If not, the schedule is paused
//     and the skip is logged. If so, the schedule is marked "due" and the owner
//     gets an in-app notice; nothing is generated without the owner's session.
//   * Signed-in owner who may still hold the schedule (view + create + export): generates ONE of their
//     own schedules (Run Now, or automatically when they open Schedules and a
//     run is due). Nobody else, Super Administrators included, can run it.
import { createClient, SupabaseClient } from 'npm:@supabase/supabase-js@2';
import { requireUserPermission } from '../_shared/authz.ts';
import { requireWorkerInvocationAsync } from '../_shared/workerAuth.ts';
import { enqueueNotificationEvent } from '../_shared/notification-dispatch.ts';
import {
  corsHeaders, executeQuery, persistRun, resolveScheduleSource,
} from '../_shared/report-generator.ts';

type Freq = 'daily' | 'weekly' | 'monthly' | 'quarterly';
const FREQS: Freq[] = ['daily', 'weekly', 'monthly', 'quarterly'];
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const GENERATE_LIMIT = 10000;
const NOT_PERMITTED = 'The owner no longer has the report permissions this schedule needs, so it was paused.';

function nextRunAt(freq: Freq, from = new Date()): Date {
  const d = new Date(from);
  if (freq === 'daily') d.setUTCDate(d.getUTCDate() + 1);
  else if (freq === 'weekly') d.setUTCDate(d.getUTCDate() + 7);
  else if (freq === 'monthly') d.setUTCMonth(d.getUTCMonth() + 1);
  else if (freq === 'quarterly') d.setUTCMonth(d.getUTCMonth() + 3);
  d.setUTCHours(7, 0, 0, 0);
  return d;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status, headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

async function pauseNotPermitted(admin: SupabaseClient, s: any, nowIso: string, by: string | null) {
  await admin.from('report_schedules').update({
    is_active: false, last_run_at: nowIso, last_status: 'skipped_owner_not_permitted', last_error: NOT_PERMITTED,
  }).eq('id', s.id);
  await admin.from('report_logs').insert({
    schedule_id: s.id, action: 'schedule_run_skipped', report_name: s.report_name,
    executed_by: s.created_by, error_message: NOT_PERMITTED,
    metadata: { triggered_by: by ? 'user' : 'job', triggered_by_user: by },
  });
}

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });

  const body = req.method === 'POST' ? await req.json().catch(() => ({})) : {};
  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });
  const nowIso = new Date().toISOString();

  // ---------- Hourly job: decide, never generate ----------
  const hasBearer = (req.headers.get('Authorization') || '').startsWith('Bearer ');
  if (!hasBearer || req.headers.get('x-worker-token')) {
    const worker = await requireWorkerInvocationAsync(req, 'run-scheduled-reports');
    if (!worker.ok) return worker.response;

    const { data: due, error } = await admin.from('report_schedules')
      .select('*').eq('is_active', true).lte('next_run_at', nowIso);
    if (error) return json({ ok: false, error: 'The schedules could not be read' });

    const results: any[] = [];
    for (const s of due || []) {
      const { data: ownerOk } = await admin.rpc('report_schedule_owner_can_run', { _owner: s.created_by });
      if (ownerOk !== true) {
        await pauseNotPermitted(admin, s, nowIso, null);
        results.push({ id: s.id, status: 'skipped_owner_not_permitted' });
        continue;
      }
      if (s.last_status !== 'due') {
        await admin.from('report_schedules').update({ last_status: 'due', last_error: null }).eq('id', s.id);
        await admin.from('report_logs').insert({
          schedule_id: s.id, action: 'schedule_due', report_name: s.report_name, executed_by: s.created_by,
          metadata: { triggered_by: 'job' },
        });
        await admin.from('notifications').insert({
          user_id: s.created_by,
          title: 'Scheduled report is due',
          message: `"${s.report_name || 'Scheduled report'}" is due. Open Reports → Schedules to generate it with your own access.`,
          type: 'info', channel: 'in_app', module: 'reports',
          entity_type: 'report_schedule', entity_id: s.id,
          source_route: '/reports',
          dedupe_key: `report-schedule-due:${s.id}:${String(s.next_run_at).slice(0, 10)}`,
        });
      }
      results.push({ id: s.id, status: 'due' });
    }
    return json({ ok: true, checked: results.length, results });
  }

  // ---------- Signed-in owner: generate one own schedule ----------
  // The owner check below (view + create + export) is the real authority; view is only the entry gate.
  const gate = await requireUserPermission(req, 'report_management', 'view');
  if (!gate.ok) return gate.response;
  const callerId = gate.userId;
  const callerClient = gate.authClient;

  const scheduleId: string | null = typeof body?.scheduleId === 'string' ? body.scheduleId : null;
  if (!scheduleId) return json({ ok: false, error: 'Choose the schedule to run' }, 400);
  if (!UUID.test(scheduleId)) return json({ ok: false, error: 'Invalid schedule reference' }, 400);

  // The caller's own access decides whether the schedule is visible at all.
  const { data: s, error: schedErr } = await callerClient
    .from('report_schedules').select('*').eq('id', scheduleId).maybeSingle();
  if (schedErr) return json({ ok: false, error: 'The schedule could not be read' });
  if (!s) return json({ ok: false, error: 'Schedule not found' }, 404);
  if (s.created_by !== callerId) {
    return json({
      ok: false,
      error: "Only the person who created this schedule can run it, because it is generated with that person's own access.",
    }, 403);
  }
  if (s.is_active !== true) {
    return json({ ok: false, error: 'This schedule is paused. Switch it on before running it.' });
  }

  const { data: ownerOk } = await admin.rpc('report_schedule_owner_can_run', { _owner: callerId });
  if (ownerOk !== true) {
    await pauseNotPermitted(admin, s, nowIso, callerId);
    return json({ ok: false, error: NOT_PERMITTED }, 403);
  }

  const freq: Freq = FREQS.includes(s.schedule_type) ? s.schedule_type : 'weekly';
  await admin.from('report_logs').insert({
    schedule_id: s.id, action: 'schedule_run_started', report_name: s.report_name,
    executed_by: callerId, metadata: { triggered_by: 'user' },
  });

  try {
    const source = resolveScheduleSource(s);
    if (!source) throw new Error('This schedule no longer points to an available report.');

    const result = await executeQuery(callerClient, {
      source,
      filters: s.filters_json || {},
      reportSlug: s.report_slug || undefined,
      selectedColumns: s.selected_columns || [],
      groupBy: s.group_by || undefined,
      sortBy: s.sort_by || undefined,
      sortDir: (s.sort_dir as 'asc' | 'desc') || 'asc',
      limit: GENERATE_LIMIT,
    });

    const { run } = await persistRun(callerClient, {
      userId: callerId,
      reportSlug: s.report_slug || undefined,
      reportName: s.report_name || s.report_slug || 'Scheduled Report',
      category: 'Scheduled',
      source,
      filters: s.filters_json || {},
      selectedColumns: s.selected_columns || [],
      groupBy: s.group_by || undefined,
      sortBy: s.sort_by || undefined,
      sortDir: (s.sort_dir as 'asc' | 'desc') || 'asc',
      result,
      scheduleId: s.id,
    });

    // Notices go only to recipients who are still active staff with report access.
    const listed: string[] = Array.isArray(s.recipients) ? s.recipients.map((r: unknown) => String(r)) : [];
    const recipients: string[] = [];
    const dropped: string[] = [];
    for (const r of listed) {
      const { data: ok } = await admin.rpc('report_schedule_recipient_ok', { _email: r });
      (ok === true ? recipients : dropped).push(r);
    }

    const lastStatus = 'completed';
    const isFirstDelivery = !s.last_run_at;
    await admin.from('report_schedules').update({
      last_run_at: nowIso,
      next_run_at: nextRunAt(freq).toISOString(),
      last_status: lastStatus,
      last_error: dropped.length ? `${dropped.length} recipient(s) no longer qualify and were not notified.` : null,
      retry_count: 0,
    }).eq('id', s.id);
    if (dropped.length) {
      await admin.from('report_logs').insert({
        schedule_id: s.id, action: 'schedule_recipients_dropped', report_name: s.report_name,
        executed_by: callerId, metadata: { dropped },
      });
    }

    // One notice per person: the owner, plus each listed recipient who still qualifies.
    // The notice carries the record count only; the report stays in the owner's history.
    const { data: recipientProfiles } = recipients.length
      ? await admin.from('profiles').select('id, email').in('email', recipients)
      : { data: [] as { id: string; email: string }[] };
    const notify = new Map<string, string | null>();
    notify.set(callerId, null);
    for (const p of recipientProfiles || []) notify.set(p.id, p.email);

    const basePayload = {
      report_name: s.report_name || s.report_slug || 'Scheduled Report',
      record_count: result.rows.length,
      export_format: s.export_format || 'csv',
      period: nowIso.slice(0, 10),
      schedule_summary: freq,
      created_by: callerId,
      run_id: run?.id || null,
    };
    for (const [userId, email] of notify) {
      await enqueueNotificationEvent(admin, {
        event_key: 'report.scheduled_delivered',
        entity_type: 'report_schedule',
        entity_id: s.id,
        payload: { ...basePayload, recipient_user_id: userId, recipient_email: email },
        idempotency_suffix: `run:${run?.id || nowIso}:${userId}`,
      });
    }
    if (isFirstDelivery) {
      await enqueueNotificationEvent(admin, {
        event_key: 'report.first_delivery_success',
        entity_type: 'report_schedule',
        entity_id: s.id,
        payload: { ...basePayload, recipient_user_id: callerId, recipient_email: null },
        idempotency_suffix: 'first',
      });
    }

    return json({
      ok: true, ran: 1,
      results: [{ id: s.id, status: lastStatus, rows: result.rows.length, runId: run?.id, notified: recipients.length, dropped: dropped.length }],
    });
  } catch (e: any) {
    const errMsg = String(e?.message || e);
    await admin.from('report_schedules').update({
      last_run_at: nowIso, last_status: 'failed', last_error: errMsg, retry_count: (s.retry_count || 0) + 1,
    }).eq('id', s.id);
    await admin.from('report_logs').insert({
      schedule_id: s.id, action: 'schedule_run_failed', report_name: s.report_name,
      executed_by: callerId, error_message: errMsg,
    });
    await enqueueNotificationEvent(admin, {
      event_key: 'report.delivery_failed',
      entity_type: 'report_schedule',
      entity_id: s.id,
      payload: {
        report_name: s.report_name || s.report_slug || 'Scheduled Report',
        error_message: errMsg.slice(0, 300),
        created_by: callerId,
        retry_count: (s.retry_count || 0) + 1,
      },
      idempotency_suffix: `fail:${nowIso.slice(0, 13)}`,
    });
    return json({ ok: false, error: errMsg, results: [{ id: s.id, status: 'failed', error: errMsg }] });
  }
});
