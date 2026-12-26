import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireUserPermission } from "../_shared/authz.ts";
import { institutionIds, staffRegulatorIds, visibleProfiles } from "./coverage.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const __authzGate = await requireUserPermission(req, "user_management", "view");
  if (!__authzGate.ok) return __authzGate.response;

  try {
    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Optional narrowing to one institution (institution Web Users tab).
    // Institution accounts are returned only for institutions the caller fully covers (all regulators).
    let licenseeId: string | null = null;
    if (req.method === "POST") {
      const body = await req.json().catch(() => null);
      const raw = body && typeof body === "object" ? (body as Record<string, unknown>).licensee_id : undefined;
      if (raw !== undefined && raw !== null) {
        if (typeof raw !== "string" || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(raw)) {
          return new Response(JSON.stringify({ error: "licensee_id must be a valid identifier" }), {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
        licenseeId = raw;
      }
    }

    let query = supabaseAdmin.from("profiles").select("*");
    if (licenseeId) query = query.eq("licensee_id", licenseeId);
    const { data: profiles, error } = await query.order("created_at", { ascending: false });

    if (error) {
      return new Response(JSON.stringify({ error: error.message }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // All-regulators rule: Super Administrator, or assigned to every regulator of the institution.
    // A coverage check that fails or errors counts as not covered.
    const actor = __authzGate.userId;
    const { data: superAdmin } = await supabaseAdmin.rpc("is_super_admin", { _user_id: actor });
    const isSuperAdmin = superAdmin === true;
    const covered = new Set<string>();
    const coveredRegulators = new Set<string>();
    const staffScopes = new Map<string, string[]>();
    if (!isSuperAdmin) {
      // A missing home regulator need not mean a missing approved responsibility.
      // Use only current, attached portfolios; never invent or assign a scope.
      const now = new Date().toISOString();
      const { data: portfolios, error: portfoliosError } = await supabaseAdmin.from('staff_portfolios')
        .select('id,user_id,regulator_id,regulatory_function_id,coverage_mode')
        .eq('status', 'active').lte('effective_from', now)
        .or(`effective_to.is.null,effective_to.gt.${now}`);
      if (portfoliosError) throw new Error('Unable to verify staff responsibilities.');
      for (let i = 0; i < (portfolios ?? []).length; i += 10) {
        await Promise.all((portfolios ?? []).slice(i, i + 10).map(async portfolio => {
          const { data: attached, error: attachmentError } = await supabaseAdmin.rpc('staff_portfolio_attaches', {
            _portfolio: portfolio.id, _coverage_mode: portfolio.coverage_mode, _function: portfolio.regulatory_function_id,
          });
          if (!attachmentError && attached === true) {
            staffScopes.set(portfolio.user_id, [...(staffScopes.get(portfolio.user_id) ?? []), portfolio.regulator_id]);
          }
        }));
      }
      const ids = institutionIds(profiles ?? []);
      for (let i = 0; i < ids.length; i += 10) {
        await Promise.all(ids.slice(i, i + 10).map(async (entityId) => {
          const { data: covers, error: coverErr } = await supabaseAdmin.rpc("sec_actor_covers_entity", { _actor: actor, _entity_id: entityId });
          if (!coverErr && covers === true) covered.add(entityId);
        }));
      }
      // Internal staff accounts are scoped by the regulator they name; a check that fails
      // or errors counts as not covered.
      const regulatorIds = staffRegulatorIds(profiles ?? [], staffScopes);
      for (let i = 0; i < regulatorIds.length; i += 10) {
        await Promise.all(regulatorIds.slice(i, i + 10).map(async (regulatorId) => {
          const { data: covers, error: coverErr } = await supabaseAdmin.rpc("sec_actor_covers_regulators", { _actor: actor, _regulators: [regulatorId] });
          if (!coverErr && covers === true) coveredRegulators.add(regulatorId);
        }));
      }
      if (licenseeId) {
        const { data: covers, error: coverErr } = await supabaseAdmin.rpc("sec_actor_covers_entity", { _actor: actor, _entity_id: licenseeId });
        if (coverErr || covers !== true) {
          return new Response(JSON.stringify({ error: "This institution is outside your regulator assignments", code: "INSTITUTION_OUT_OF_SCOPE" }), {
            status: 403,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
      }
    }

    return new Response(JSON.stringify({ profiles: visibleProfiles(profiles ?? [], covered, coveredRegulators, isSuperAdmin, staffScopes) }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
