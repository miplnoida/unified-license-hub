import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Scheduled prudential monitoring sweep (canonical — PRU-CANON-001).
//
// Pages through every supervised institution with the server work list
// `prudential_sweep_targets` (fixed order, no ceiling). For each institution it
// evaluates the ACCEPTED version of its latest accepted reporting with the
// canonical detector `_prudential_canonical_detect_run`. Institutions with no
// accepted filing are counted as scanned and skipped. Acceptance itself already
// runs detection (`trg_prudential_detect_on_acceptance`); this sweep is the backstop.
//
// Idempotent: a re-run carries an identical breach forward (link row only) —
// no new breach, notice or escalation. Writes one `prudential_data_feed_logs`
// row (`feed_type = 'scheduled_sweep'`) per run.
//
// Outcome: `status = 'failed'` when any institution or any risk recompute
// failed (counts and errors in `metadata`), `success` only when none did.


import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireWorkerOrPrudentialUser } from "../_shared/prudentialSweepAuth.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });


  const __workerGate = await requireWorkerOrPrudentialUser(req, "prudential-monitoring-sweep");
  if (!__workerGate.ok) return __workerGate.response!;
  const url = Deno.env.get("SUPABASE_URL")!;
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const admin = createClient(url, service);

  // Optional auth: cron POSTs with just the anon key; a UI-triggered call
  // carries a real user token. We resolve actor id when possible for audit.
  let actorId: string | null = __workerGate.actorId;
  const auth = req.headers.get("authorization");
  if (auth) {
    try {
      const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
      const userClient = createClient(url, anon, { global: { headers: { Authorization: auth } } });
      const { data } = await userClient.auth.getClaims(auth.replace(/^Bearer\s+/i, "").trim());
      actorId = (data?.claims?.sub as string | undefined) ?? actorId;
    } catch { /* ignore */ }
  }

  // Read trigger up-front so we can log it and short-circuit dupes.
  const preBody = await req.clone().json().catch(() => ({} as any));
  const trigger: 'scheduled' | 'manual' = preBody?.trigger === 'scheduled' ? 'scheduled' : 'manual';

  // Duplicate-run guard: skip if another run started in the last 15 min and is still marked started
  const fifteenMinAgo = new Date(Date.now() - 15 * 60 * 1000).toISOString();
  const { data: running } = await admin
    .from('prudential_data_feed_logs')
    .select('id')
    .eq('source', 'prudential-monitoring-sweep')
    .eq('status', 'started')
    .gt('started_at', fifteenMinAgo)
    .limit(1)
    .maybeSingle();
  if (running) {
    return new Response(JSON.stringify({ ok: true, skipped: true, reason: 'already_running' }), {
      headers: { ...cors, 'Content-Type': 'application/json' }, status: 200,
    });
  }

  // Insert the "started" feed log row up front, then patch it at end with the outcome.
  const startedAt = new Date().toISOString();
  const { data: logRow } = await admin
    .from("prudential_data_feed_logs")
    .insert({
      source: "prudential-monitoring-sweep",
      feed_type: "scheduled_sweep",
      status: "started",
      started_at: startedAt,
      triggered_by: actorId,
      metadata: { trigger },
    })
    .select()
    .single();
  const logId: string | null = (logRow as any)?.id ?? null;


  const summary = {
    entities_scanned: 0,
    // Canonical terminology: one accepted filing version evaluated per entity.
    canonical_versions_evaluated: 0,
    // Retained for existing dashboard readers (same count as above).
    returns_evaluated: 0,
    skipped_no_accepted: 0,
    breaches_new: 0,
    warnings_new: 0,
    carried_forward: 0,
    not_evaluated: 0,
    detection_runs: [] as string[],
    failed: 0,
    recompute_failed: 0,
    errors: [] as Array<{ entity_id: string; stage: 'detection' | 'risk_recompute'; error: string }>,
  };
  const PAGE_SIZE = 500;
  const MAX_LOGGED_ERRORS = 200;
  const pushError = (entity_id: string, stage: 'detection' | 'risk_recompute', error: string) => {
    if (summary.errors.length < MAX_LOGGED_ERRORS) summary.errors.push({ entity_id, stage, error });
  };

  try {
    const body = await req.json().catch(() => ({} as any));
    const entityIdFilter: string | undefined = body?.entity_id;

    const touchedEntities: string[] = [];
    let cursor: string | null = null;

    // Page through every supervised institution in a fixed order. A single
    // institution can be targeted with `entity_id` ("Run sweep now" for one tenant).
    for (;;) {
      const { data: page, error: pageErr } = await admin.rpc("prudential_sweep_targets", {
        _after: cursor, _limit: PAGE_SIZE, _entity_id: entityIdFilter ?? null,
      });
      if (pageErr) throw pageErr;
      const rows = (page as Array<{ entity_id: string; return_filing_version_id: string | null }>) ?? [];
      if (!rows.length) break;

      for (const t of rows) {
        summary.entities_scanned += 1;
        if (!t.return_filing_version_id) { summary.skipped_no_accepted += 1; continue; }
        try {
          const { data: run, error: detErr } = await admin.rpc("_prudential_canonical_detect_run", {
            _return_filing_version_id: t.return_filing_version_id,
            _trigger_kind: trigger === "scheduled" ? "scheduled_sweep" : "manual_sweep",
            _actor: actorId,
          });
          if (detErr) throw detErr;

          summary.canonical_versions_evaluated += 1;
          summary.returns_evaluated += 1;
          summary.breaches_new += Number((run as any)?.breaches_created ?? 0);
          summary.warnings_new += Number((run as any)?.warnings_created ?? 0);
          summary.carried_forward += Number((run as any)?.carried_forward ?? 0);
          summary.not_evaluated += Number((run as any)?.not_evaluated ?? 0);
          const runId = (run as any)?.detection_run_id ?? (run as any)?.run_id ?? null;
          if (runId && summary.detection_runs.length < 1000) summary.detection_runs.push(runId);
          touchedEntities.push(t.entity_id);
        } catch (e) {
          summary.failed += 1;
          const msg = e instanceof Error ? e.message : (e as any)?.message ?? JSON.stringify(e);
          pushError(t.entity_id, 'detection', msg);
        }
      }

      cursor = rows[rows.length - 1].entity_id;
      if (rows.length < PAGE_SIZE) break;
    }

    // Recompute composite risk scores for entities whose filings we evaluated.
    // A failed recompute is a failure of the run, never swallowed.
    for (const entityId of touchedEntities) {
      try {
        const { data: rr, error: rrErr } = await admin.functions.invoke("risk-score-recompute", { body: { entity_id: entityId } });
        if (rrErr) throw rrErr;
        if (!rr || (rr as any).ok !== true || Number((rr as any).failed ?? 0) > 0) {
          const first = (rr as any)?.errors?.[0]?.error;
          throw new Error((rr as any)?.error ?? first ?? 'risk score recompute did not complete');
        }
      } catch (e) {
        summary.recompute_failed += 1;
        const msg = e instanceof Error ? e.message : (e as any)?.message ?? JSON.stringify(e);
        pushError(entityId, 'risk_recompute', msg);
      }
    }

    const anyFailure = summary.failed + summary.recompute_failed > 0;
    const failureMessage = anyFailure
      ? `${summary.failed} institution(s) failed detection, ${summary.recompute_failed} risk recompute(s) failed`
      : null;

    if (logId) {
      await admin
        .from("prudential_data_feed_logs")
        .update({
          status: anyFailure ? "failed" : "success",
          error: failureMessage,
          row_count: summary.returns_evaluated,
          completed_at: new Date().toISOString(),
          metadata: { trigger, ...summary },
        })
        .eq("id", logId);
    }

    return new Response(JSON.stringify({ ok: !anyFailure, error: failureMessage ?? undefined, ...summary }), {
      headers: { ...cors, "Content-Type": "application/json" }, status: 200,
    });
  } catch (e) {
    const message = e instanceof Error ? e.message : String(e);
    if (logId) {
      await admin
        .from("prudential_data_feed_logs")
        .update({
          status: "failed", error: message,
          completed_at: new Date().toISOString(),
          metadata: { trigger, ...summary },
        })
        .eq("id", logId);
    }
    return new Response(JSON.stringify({ ok: false, error: message, ...summary }), {
      headers: { ...cors, "Content-Type": "application/json" }, status: 200,
    });
  }
});
