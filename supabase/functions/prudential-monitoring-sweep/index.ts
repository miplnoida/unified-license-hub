import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Scheduled prudential monitoring sweep (canonical — PRU-CANON-001).
//
// Iterates supervised licensees, selects each entity's latest eligible canonical
// filing version (`return_filings` -> `return_filing_versions` ordered by the
// reporting period), and runs the canonical detector
// `_prudential_canonical_detect_run(version_id, trigger_kind, actor)`, which
// owns metric evaluation, threshold warnings/breaches and EWI signals.
//
// No legacy Returns truth (`returns_filed`) and no legacy `prudential_ewi_evaluate`
// call participate in this path; those remain only for historical compatibility
// elsewhere.
//
// Idempotent: the detector dedupes on its natural keys and records one
// `prudential_detection_runs` row per version evaluated. Writes one
// `prudential_data_feed_logs` row (`feed_type = 'scheduled_sweep'`) per run.
//
// Invocation:
//   - pg_cron POST from an installed cron job (daily), or
//   - "Run sweep now" button on /prudential/dashboard (authenticated).
//
// Failures per-entity never abort the whole batch; they are counted, and the
// final log row records `status = 'failed'` whenever any entity or risk
// recompute failed (counts and errors in metadata), otherwise `success`.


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
    // Canonical terminology: one canonical filing version evaluated per entity.
    canonical_versions_evaluated: 0,
    // Retained for existing dashboard readers (same count as above).
    returns_evaluated: 0,
    detection_runs: [] as string[],
    failed: 0,
    errors: [] as Array<{ entity_id: string; error: string }>,
  };

  try {
    const body = await req.json().catch(() => ({} as any));
    const entityIdFilter: string | undefined = body?.entity_id;

    // Load supervised entities (all active licensees). Restrict to a single
    // entity when the caller passes `entity_id` — used by "Run sweep now"
    // for a single tenant on the dashboard.
    // PRU-01: every supervised entity is scanned (paged, no fixed cap).
    const licensees: Array<{ id: string; sector_id: string | null }> = [];
    if (entityIdFilter) {
      const { data, error: licErr } = await admin.from("licensees").select("id, sector_id").eq("id", entityIdFilter);
      if (licErr) throw licErr;
      licensees.push(...((data as any[]) ?? []));
    } else {
      for (let from = 0; ; from += 1000) {
        const { data, error: licErr } = await admin.from("licensees").select("id, sector_id")
          .order("id").range(from, from + 999);
        if (licErr) throw licErr;
        const page = (data as any[]) ?? [];
        licensees.push(...page);
        if (page.length < 1000) break;
      }
    }

    const touchedEntities = new Set<string>();

    for (const l of licensees) {
      summary.entities_scanned += 1;
      try {
        // PRU-01/PRU-17: the latest reporting period's filing is evaluated on its accepted version, or, when
        // nothing is accepted yet, on its latest submitted version. No list is truncated before sorting.
        const filingRows: any[] = [];
        for (let from = 0; ; from += 1000) {
          const { data, error: fErr } = await admin
            .from("return_filings")
            .select("id, status, accepted_version_id, reporting_periods(period_end)")
            .eq("entity_id", l.id)
            .neq("status", "WITHDRAWN")
            .order("id")
            .range(from, from + 999);
          if (fErr) throw fErr;
          const page = (data as any[]) ?? [];
          filingRows.push(...page);
          if (page.length < 1000) break;
        }
        if (!filingRows.length) continue;
        filingRows.sort((x, y) => {
          const px = x.reporting_periods?.period_end ?? "";
          const py = y.reporting_periods?.period_end ?? "";
          if (px === py) return 0;
          return px < py ? 1 : -1;
        });

        let versionId: string | null = null;
        for (const f of filingRows) {
          if (f.accepted_version_id) { versionId = f.accepted_version_id; break; }
          const { data: v, error: vErr } = await admin.from("return_filing_versions").select("id")
            .eq("return_filing_id", f.id).in("status", ["SUBMITTED", "UNDER_REVIEW"])
            .order("version_number", { ascending: false }).limit(1).maybeSingle();
          if (vErr) throw vErr;
          if (v?.id) { versionId = v.id; break; }
        }
        if (!versionId) continue;

        const { data: run, error: detErr } = await admin.rpc("_prudential_canonical_detect_run", {
          _return_filing_version_id: versionId,
          _trigger_kind: trigger === "scheduled" ? "scheduled_sweep" : "manual_sweep",
          _actor: actorId,
        });
        if (detErr) throw detErr;

        summary.canonical_versions_evaluated += 1;
        summary.returns_evaluated += 1;
        const runId = (run as any)?.detection_run_id ?? (run as any)?.run_id ?? null;
        if (runId) summary.detection_runs.push(runId);
        touchedEntities.add(l.id);
      } catch (e) {
        summary.failed += 1;
        const msg = e instanceof Error ? e.message : (e as any)?.message ?? JSON.stringify(e);
        summary.errors.push({ entity_id: l.id, error: msg });
      }
    }

    // PRU-02: risk recompute failures are counted and reported, never swallowed.
    let recomputeFailed = 0;
    for (const entityId of touchedEntities) {
      const { error: rcErr } = await admin.functions.invoke("risk-score-recompute", { body: { entity_id: entityId } });
      if (rcErr) {
        recomputeFailed += 1;
        summary.errors.push({ entity_id: entityId, error: "Risk recompute failed: " + rcErr.message });
      }
    }
    const runFailed = summary.failed > 0 || recomputeFailed > 0;

    if (logId) {
      await admin
        .from("prudential_data_feed_logs")
        .update({
          status: runFailed ? "failed" : "success",
          row_count: summary.returns_evaluated,
          completed_at: new Date().toISOString(),
          metadata: { trigger, ...summary, risk_recompute_failed: recomputeFailed },
        })
        .eq("id", logId);
    }

    return new Response(JSON.stringify({ ok: !runFailed, ...summary, risk_recompute_failed: recomputeFailed }), {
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
