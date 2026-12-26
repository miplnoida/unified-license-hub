import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Phase 5.4 — Composite risk scoring recompute
// Aggregates supervisory signals per licensee and writes a composite score/band.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { corsHeaders } from 'npm:@supabase/supabase-js@2/cors';
import { requireWorkerInvocationAsync } from "../_shared/workerAuth.ts";

interface Weights {
  prudential_breaches: number;
  open_complaints: number;
  overdue_returns: number;
  open_enforcement: number;
  inspection_findings: number;
  fp_alerts: number;
}
interface BandThresholds { medium: number; high: number; critical: number; }

// Caps normalise raw counts into 0..1 before weighting.
const CAPS: Record<keyof Weights, number> = {
  prudential_breaches: 5,
  open_complaints: 10,
  overdue_returns: 5,
  open_enforcement: 3,
  inspection_findings: 5,
  fp_alerts: 3,
};

function periodKey(d = new Date()): string {
  const y = d.getUTCFullYear();
  const q = Math.floor(d.getUTCMonth() / 3) + 1;
  return `${y}-Q${q}`;
}

function band(score: number, t: BandThresholds): string {
  if (score >= t.critical) return 'critical';
  if (score >= t.high) return 'high';
  if (score >= t.medium) return 'medium';
  return 'low';
}

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });


  const __workerGate = await requireWorkerInvocationAsync(req, "risk-score-recompute");
  if (!__workerGate.ok) return __workerGate.response;
  try {
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
    );

    const body = await req.json().catch(() => ({} as any));
    const singleEntityId: string | undefined = body?.entity_id;
    const pKey: string = body?.period_key || periodKey();

    // Load active weights.
    const { data: wRow } = await supabase
      .from('risk_score_weights')
      .select('weights, band_thresholds')
      .eq('is_active', true).order('created_at', { ascending: false }).limit(1).maybeSingle();
    const weights: Weights = (wRow?.weights as any) ?? {
      prudential_breaches: 25, open_complaints: 15, overdue_returns: 15,
      open_enforcement: 20, inspection_findings: 15, fp_alerts: 10,
    };
    const thresholds: BandThresholds = (wRow?.band_thresholds as any) ?? { medium: 25, high: 50, critical: 75 };

    // Load licensees.
    let licQ = supabase.from('licensees').select('id, status');
    if (singleEntityId) licQ = licQ.eq('id', singleEntityId);
    const { data: licensees, error: licErr } = await licQ;
    if (licErr) throw licErr;

    // Counted in one database call from the registers in use; a failed count stops the run
    // instead of being scored as zero.
    const { data: countRows, error: countErr } = await supabase.rpc('risk_score_signal_counts', {
      _entity_id: singleEntityId ?? null,
    }).range(0, 9999);
    if (countErr) throw countErr;
    const counts = new Map(((countRows ?? []) as any[]).map((r) => [String(r.entity_id), r]));

    const results: any[] = [];
    const failures: Array<{ entity_id: string; error: string }> = [];

    for (const lic of licensees ?? []) {
      const eid = (lic as any).id as string;

      const c = counts.get(eid);
      if (!c) { failures.push({ entity_id: eid, error: 'signal counts missing' }); continue; }
      const components: Record<keyof Weights, number> = {
        prudential_breaches: Number(c.prudential_breaches),
        open_complaints: Number(c.open_complaints),
        overdue_returns: Number(c.overdue_returns),
        open_enforcement: Number(c.open_enforcement),
        inspection_findings: Number(c.inspection_findings),
        fp_alerts: Number(c.fp_alerts),
      };

      // Weighted normalised score 0..100.
      let totalWeight = 0; let accum = 0;
      (Object.keys(weights) as (keyof Weights)[]).forEach((k) => {
        const w = Number(weights[k]) || 0;
        const cap = CAPS[k] || 1;
        const normalised = Math.min(1, (components[k] || 0) / cap);
        accum += w * normalised;
        totalWeight += w;
      });
      const score = totalWeight > 0 ? Math.round((accum / totalWeight) * 100) : 0;
      const b = band(score, thresholds);

      // Mark previous current record as historical then upsert.
      const { error: prevErr } = await supabase.from('entity_risk_scores')
        .update({ is_current: false })
        .eq('entity_id', eid).neq('period_key', pKey).eq('is_current', true);
      if (prevErr) { failures.push({ entity_id: eid, error: `previous score: ${prevErr.message}` }); continue; }

      const { error: upErr } = await supabase.from('entity_risk_scores')
        .upsert({
          entity_id: eid, period_key: pKey, score, band: b,
          components, weights, is_current: true, computed_at: new Date().toISOString(),
        }, { onConflict: 'entity_id,period_key' });
      if (upErr) {
        console.error('upsert error', eid, upErr.message);
        failures.push({ entity_id: eid, error: `save: ${upErr.message}` });
        continue;
      }

      results.push({ entity_id: eid, score, band: b, components });
    }

    return new Response(JSON.stringify({
      ok: failures.length === 0, count: results.length, failed: failures.length,
      errors: failures.slice(0, 100), period_key: pKey, results,
    }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  } catch (e: any) {
    console.error('risk-score-recompute error', e);
    return new Response(JSON.stringify({ ok: false, error: e?.message ?? String(e) }), {
      status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  }
});
