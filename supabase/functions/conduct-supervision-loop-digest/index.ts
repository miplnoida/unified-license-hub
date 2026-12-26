import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Weekly unresolved-risk digest for the Supervision Loop dashboard (MCS-MON-002).
//
// Aggregates the same unresolved supervisory risks shown on
// /conduct/supervision-loop and dispatches one notification event carrying the
// summary, so conduct supervisors are prompted even if nobody opens the board.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';
import { corsHeaders } from 'npm:@supabase/supabase-js@2/cors';
import { requireWorkerInvocationAsync } from '../_shared/workerAuth.ts';

// deno-lint-ignore no-explicit-any
type Any = any;

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });

  const gate = await requireWorkerInvocationAsync(req, 'conduct-supervision-loop-digest');
  if (!gate.ok) return gate.response;

  const supa = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  );

  try {
    const { data, error } = await supa.rpc('conduct_supervision_unresolved_risks', {
      _entity_id: null,
      _sector_id: null,
    });
    if (error) throw new Error(error.message);

    const risks = (data as Any[]) ?? [];
    if (risks.length === 0) {
      return json({ ok: true, risks: 0, dispatched: false });
    }

    const count = (rows: Any[]) => rows.reduce((acc: Record<string, number>, r) => {
      const key = String(r.severity ?? 'unknown');
      acc[key] = (acc[key] ?? 0) + 1;
      return acc;
    }, {});
    const bySeverity = count(risks);

    // The digest names institutions, so each regulator is told about its own institutions only.
    const byRegulator = new Map<string, Any[]>();
    for (const entityId of new Set(risks.map((r) => String(r.entity_id)))) {
      const { data: regulators, error: regulatorError } = await supa.rpc('institution_regulator_ids', { _entity: entityId });
      if (regulatorError) throw new Error(regulatorError.message);
      for (const regulator of (regulators as string[] | null) ?? []) {
        byRegulator.set(regulator, [...(byRegulator.get(regulator) ?? []), ...risks.filter((r) => String(r.entity_id) === entityId)]);
      }
    }

    let dispatched = false;
    for (const [regulator, own] of byRegulator) {
      try {
        await supa.functions.invoke('dispatch-notification-event', {
          body: {
            event_key: 'conduct_supervision_unresolved_risk_digest',
            entity_type: 'conduct_supervision_loop',
            entity_id: regulator,
            payload: {
              total: own.length,
              by_severity: count(own),
              items: own.slice(0, 15).map((r) => ({ entity: r.entity, severity: r.severity, reason: r.reason, link: r.target_href })),
              dashboard_url: '/conduct/supervision-loop',
              generated_at: new Date().toISOString(),
            },
          },
        });
        dispatched = true;
      } catch (_e) {
        // Delivery failures are handled by the notification pipeline's own retries.
      }
    }

    return json({ ok: true, risks: risks.length, by_severity: bySeverity, dispatched });
  } catch (e) {
    return json({ ok: false, error: (e as Error).message }, 500);
  }
});
