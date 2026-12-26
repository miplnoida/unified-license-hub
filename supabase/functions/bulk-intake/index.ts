import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireUserPermission } from "../_shared/authz.ts";
import { onBehalfDecision, type NamedProfile } from "./onBehalf.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

interface RowIn {
  row_number: number;
  applicant_email?: string;
  license_type?: string;
  regulator_id?: string;
  data?: Record<string, unknown>;
}

interface RowResult {
  row_number: number;
  status: "ok" | "error";
  errors: string[];
  applicant_id?: string;
  license_type?: string;
  application_id?: string;
  application_number?: string;
}

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });


  // DEF-E4-57: bulk intake has its own permission (Application Management → Import), the one the
  // screen actions carry. It is never the complaint permission.
  const __authzGate = await requireUserPermission(req, "application_management", "import");
  if (!__authzGate.ok) return __authzGate.response;
  try {
    const admin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return json({ error: "Unauthorized" }, 401);
    }
    // Identity comes from the gate's verified token claims. A second
    // auth.getUser() round-trip can fail with "session not found" after a
    // refresh-token rotation and would surface as a bogus 401.
    const originatorId = __authzGate.userId;

    const body = await req.json().catch(() => ({}));
    const action = String(body?.action || "validate");
    const workflowTypeKey = String(body?.workflow_type_key || "").trim();
    const rows: RowIn[] = Array.isArray(body?.rows) ? body.rows : [];

    if (!workflowTypeKey) return json({ error: "workflow_type_key required" }, 400);
    if (rows.length === 0) return json({ error: "No rows supplied" }, 400);
    if (rows.length > 500) return json({ error: "Max 500 rows per batch" }, 400);

    // Workflow type gate
    const { data: wf, error: wfErr } = await admin
      .from("approval_workflow_types")
      .select("key, display_label, bulk_intake_enabled, is_active")
      .eq("key", workflowTypeKey)
      .maybeSingle();
    if (wfErr) return json({ error: wfErr.message }, 500);
    if (!wf) return json({ error: `Workflow type '${workflowTypeKey}' not found` }, 400);
    if (!wf.is_active) return json({ error: `Workflow type '${workflowTypeKey}' is not active` }, 400);
    if (!wf.bulk_intake_enabled) {
      return json({ error: `Bulk intake is not enabled for '${wf.display_label}'` }, 400);
    }

    // Resolve applicant_email → profile id in a single batch query
    const emails = Array.from(
      new Set(
        rows
          .map((r) => (r.applicant_email || "").trim().toLowerCase())
          .filter(Boolean),
      ),
    );
    const emailToProfile = new Map<string, NamedProfile>();
    // DEF-E4-56: filing in another person's name needs the all-regulators rule over that
    // person's institution (or Super Administrator). A check that fails or errors is not covered.
    const covered = new Set<string>();
    let isSuperAdmin = false;
    if (emails.length > 0) {
      const { data: profs, error: profErr } = await admin
        .from("profiles")
        .select("id, email, licensee_id")
        .in("email", emails);
      if (profErr) return json({ error: profErr.message }, 500);
      for (const p of (profs ?? []) as Array<{ id: string; email: string | null; licensee_id: string | null }>) {
        if (p.email) emailToProfile.set(String(p.email).toLowerCase(), { id: p.id, licensee_id: p.licensee_id });
      }
      const { data: superAdmin } = await admin.rpc("is_super_admin", { _user_id: originatorId });
      isSuperAdmin = superAdmin === true;
      if (!isSuperAdmin) {
        const ids = [...new Set([...emailToProfile.values()]
          .filter((p) => p.id !== originatorId && !!p.licensee_id)
          .map((p) => p.licensee_id as string))];
        for (let i = 0; i < ids.length; i += 10) {
          await Promise.all(ids.slice(i, i + 10).map(async (entityId) => {
            const { data: covers, error: coverErr } = await admin.rpc("sec_actor_covers_entity", { _actor: originatorId, _entity_id: entityId });
            if (!coverErr && covers === true) covered.add(entityId);
          }));
        }
      }
    }

    const regulatorCover = new Map<string, boolean>();
    const coversRegulator = async (id: string) => {
      if (!regulatorCover.has(id)) {
        const { data: ok, error: coverErr } = await admin.rpc("sec_actor_covers_regulators", { _actor: originatorId, _regulators: [id] });
        regulatorCover.set(id, !coverErr && ok === true);
      }
      return regulatorCover.get(id) === true;
    };
    const results: RowResult[] = [];
    for (const r of rows) {
      const errs: string[] = [];
      const licenseType = (r.license_type || "").trim();
      if (!licenseType) errs.push("license_type is required");

      let applicantId: string | undefined;
      const email = (r.applicant_email || "").trim().toLowerCase();
      const decision = onBehalfDecision(email, originatorId, emailToProfile.get(email), covered, isSuperAdmin);
      if (decision.ok) applicantId = decision.applicantId;
      else errs.push(decision.error);

      // An officer files only for a regulator they are authorised for.
      if (r.regulator_id && !(await coversRegulator(String(r.regulator_id)))) errs.push("You are not authorised for this regulator");

      results.push({
        row_number: r.row_number,
        status: errs.length ? "error" : "ok",
        errors: errs,
        applicant_id: applicantId,
        license_type: licenseType,
      });
    }

    if (action === "validate") {
      return json({
        workflow_type: wf,
        total: rows.length,
        errors: results.filter((r) => r.status === "error").length,
        rows: results,
      });
    }

    // action === 'commit' — only insert rows that validated
    if (action !== "commit") return json({ error: "Unknown action" }, 400);
    if (results.some((r) => r.status === "error")) {
      return json({ error: "Refusing to commit — some rows have errors", rows: results }, 200);
    }

    let created = 0;
    for (let i = 0; i < rows.length; i++) {
      const r = rows[i];
      const meta = results[i];
      const { data: ins, error: insErr } = await admin
        .from("applications")
        .insert({
          applicant_id: meta.applicant_id!,
          license_type: meta.license_type!,
          status: "draft",
          data: r.data ?? {},
          regulator_id: r.regulator_id || null,
          assigned_to: originatorId,
          assigned_by: originatorId,
          // DEF-E4-59: immutable record of the filing officer (separation of duties).
          filed_by: meta.applicant_id === originatorId ? null : originatorId,
          assigned_at: new Date().toISOString(),
        })
        .select("id, application_number")
        .single();
      if (insErr) {
        meta.status = "error";
        meta.errors.push(insErr.message);
      } else {
        meta.application_id = ins.id;
        meta.application_number = ins.application_number;
        created++;
      }
    }

    // Best-effort audit log
    await admin.from("audit_logs").insert({
      action: "application.bulk_intake",
      entity_type: "application",
      entity_id: null,
      user_id: originatorId,
      new_value: { workflow_type: workflowTypeKey, created, total: rows.length },
    });

    return json({ created, total: rows.length, rows: results });
  } catch (e) {
    return json({ error: (e as Error).message || "Unexpected error" }, 500);
  }
});

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
