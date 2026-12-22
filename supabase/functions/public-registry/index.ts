import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Public Registry (no auth) - exposes sanitized, publishable data:
//   ?action=licensees&q=&sector=&limit=&offset=   -> active licenses
//   ?action=licensee&id=<license_id>              -> single license + open enforcement count
//   ?action=enforcement&limit=&offset=            -> closed/published enforcement outcomes
//   ?action=stats                                 -> counts for landing page
//
// Only whitelisted fields are ever returned.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { buildCorsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { markPublicFunction } from "../_shared/publicFunction.ts";
markPublicFunction('Public read of published licensees / registrations');

// Canonical public.licenses columns. `issue_date` / `expiry_date` / `licensee_id`
// never existed on this table; the stale names made the whole registry return
// HTTP 500 (RF-17/RF-18). There is no licenses -> licensees FK: the relationship
// is the reverse one (licensees.license_id -> licenses.id), so the licensee is
// embedded through that constraint and arrives as an array.
// `holder_id` is read only to find the institution of a later licence; it is never returned.
const SAFE_LICENSE_FIELDS =
  "id, license_number, license_type, status, issued_at, valid_from, valid_until, holder_id";
const LICENSEE_EMBED = "licensees!licensees_license_id_fkey(id, name, sector_id, sectors(name))";

/** Reverse-FK embeds arrive as arrays; collapse to the single holder. */
function holder(row: Record<string, unknown> | null): Record<string, any> | null {
  const v = (row as any)?.licensees;
  return Array.isArray(v) ? (v[0] ?? null) : ((v as any) ?? null);
}

/**
 * An institution's later licences are linked to it by the licence's holder, not by the
 * institution's first-licence link, so the embed above is empty for them. Fill those rows from
 * the institution record. A holder that is not an institution (older personal records) stays
 * unnamed: a person's name is never published here.
 */
async function fillHolders(admin: any, rows: Record<string, any>[]): Promise<void> {
  const missing = rows.filter((r) => !holder(r) && r.holder_id).map((r) => r.holder_id as string);
  if (missing.length === 0) return;
  const { data } = await admin
    .from("licensees")
    .select("id, name, sector_id, sectors(name)")
    .in("id", Array.from(new Set(missing)));
  const byId = new Map(((data as any[]) || []).map((l) => [l.id, l]));
  for (const r of rows) {
    if (!holder(r) && r.holder_id && byId.has(r.holder_id)) r.licensees = [byId.get(r.holder_id)];
  }
}

/** The register shows calendar dates only. */
const dateOnly = (v: unknown): string | null => (typeof v === "string" && v.length >= 10 ? v.slice(0, 10) : null);

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  const pre = handleCorsPreflight(req);
  if (pre) return pre;
  const cors = buildCorsHeaders(req);
  const json = (b: unknown, status = 200) =>
    new Response(JSON.stringify(b), { status, headers: { ...cors, "Content-Type": "application/json" } });

  try {
    const url = new URL(req.url);
    const action = url.searchParams.get("action") || "stats";
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

    if (action === "stats") {
      const [lic, enf, sect] = await Promise.all([
        admin.from("licenses").select("id", { count: "exact", head: true }).eq("status", "active"),
        admin.from("enforcement_actions").select("id", { count: "exact", head: true }).eq("publication_state", "published"),
        admin.from("sectors").select("id", { count: "exact", head: true }),
      ]);
      return json({
        active_licenses: lic.count || 0,
        published_enforcements: enf.count || 0,
        sectors: sect.count || 0,
      });
    }

    if (action === "licensees") {
      const q = (url.searchParams.get("q") || "").trim();
      const limit = Math.min(parseInt(url.searchParams.get("limit") || "25"), 100);
      const offset = Math.max(parseInt(url.searchParams.get("offset") || "0"), 0);
      let query = admin
        .from("licenses")
        .select(`${SAFE_LICENSE_FIELDS}, ${LICENSEE_EMBED}`, { count: "exact" })
        .eq("status", "active")
        .order("issued_at", { ascending: false })
        .range(offset, offset + limit - 1);
      if (q) query = query.ilike("license_number", `%${q}%`);
      const { data, error, count } = await query;
      if (error) return json({ error: error.message }, 500);
      await fillHolders(admin, (data || []) as Record<string, any>[]);
      const rows = (data || []).map((r: any) => ({
        id: r.id,
        license_number: r.license_number,
        license_type: r.license_type,
        issue_date: dateOnly(r.issued_at),
        expiry_date: dateOnly(r.valid_until),
        licensee_name: holder(r)?.name || null,
        sector_name: holder(r)?.sectors?.name || null,
      }));
      return json({ rows, total: count || 0 });
    }

    if (action === "licensee") {
      const id = url.searchParams.get("id");
      if (!id) return json({ error: "id required" }, 400);
      const { data: lic } = await admin
        .from("licenses")
        .select(`${SAFE_LICENSE_FIELDS}, ${LICENSEE_EMBED}`)
        .eq("id", id).eq("status", "active").maybeSingle();
      if (!lic) return json({ error: "not found" }, 404);
      await fillHolders(admin, [lic as Record<string, any>]);
      const licensee_id = holder(lic)?.id ?? null;
      const { count: enfCount } = await admin
        .from("enforcement_actions")
        .select("id", { count: "exact", head: true })
        .eq("entity_id", licensee_id)
        .eq("publication_state", "published");
      return json({
        license: {
          id: lic.id,
          license_number: lic.license_number,
          license_type: lic.license_type,
          issue_date: dateOnly((lic as any).issued_at),
          expiry_date: dateOnly((lic as any).valid_until),
          licensee_name: holder(lic)?.name || null,
          sector_name: holder(lic)?.sectors?.name || null,
        },
        enforcement_count: enfCount || 0,
      });
    }

    if (action === "enforcement") {
      const limit = Math.min(parseInt(url.searchParams.get("limit") || "25"), 100);
      const offset = Math.max(parseInt(url.searchParams.get("offset") || "0"), 0);
      const { data, error, count } = await admin
        .from("enforcement_actions")
        .select("id, enforcement_type, decision_outcome, decision_at, closed_at, public_summary, licensees(name)", { count: "exact" })
        .eq("publication_state", "published")
        .order("decision_at", { ascending: false, nullsFirst: false })
        .range(offset, offset + limit - 1);
      if (error) return json({ error: error.message }, 500);
      // Only the independently authorised public fields leave the server: never the internal
      // rationale, evidence, representations, penalty workings or officer identities.
      const rows = (data || []).map((r: any) => ({
        id: r.id,
        enforcement_type: r.enforcement_type,
        decision_outcome: r.decision_outcome,
        decision_at: r.decision_at || r.closed_at,
        public_summary: r.public_summary,
        licensee_name: r.licensees?.name || null,
      }));
      return json({ rows, total: count || 0 });
    }

    return json({ error: "unknown action" }, 400);
  } catch (e) {
    return json({ error: e instanceof Error ? e.message : String(e) }, 500);
  }
});
