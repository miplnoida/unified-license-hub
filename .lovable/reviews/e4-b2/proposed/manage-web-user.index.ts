import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireUserPermission } from "../_shared/authz.ts";
import { isQaEmail } from "../_shared/qa-suppression.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const __authzGate = await requireUserPermission(req, "user_management", "edit");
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

    // Verify caller is admin/super_admin
    const token = authHeader.replace("Bearer ", "");
    const { data: { user: caller } } = await supabaseAdmin.auth.getUser(token);
    if (!caller) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    // S4 (DEF-E4-02): authority no longer comes from the profile's role field
    // (which the account holder can edit); it comes from the permission gate
    // above plus the target check below.

    const { action, user_id, updates } = await req.json();
    if (!user_id || !action) {
      return new Response(JSON.stringify({ error: "user_id and action are required" }), {
        status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // S4 (DEF-E4-02): the target account must be one the caller may manage
    // (not a protected administrator, not above the caller, inside regulator scope).
    {
      const { data: manageable, error: manageErr } = await supabaseAdmin.rpc("sec_can_manage_user", { _actor: (__authzGate as any).userId, _target: user_id, _operation: action === "delete" ? "delete" : "edit" });
      if (manageErr || manageable !== true) {
        return new Response(JSON.stringify({ error: "You are not allowed to manage this account", code: "TARGET_NOT_MANAGEABLE" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    if (action === "update") {
      const allowed: Record<string, any> = {};
      const fields = ["full_name", "username", "position", "gender", "user_type", "status"];
      for (const f of fields) {
        if (updates && updates[f] !== undefined) allowed[f] = updates[f];
      }
      // S4 v3: operation-specific authority. Changing the account type is a privilege change and is
      // Super-Administrator-only; changing the status needs the status authority as well as edit.
      if (allowed.user_type !== undefined) {
        const { data: callerIsSuper } = await supabaseAdmin.rpc("is_super_admin", { _user_id: (__authzGate as any).userId });
        if (callerIsSuper !== true) {
          return new Response(JSON.stringify({ error: "Only a Super Administrator can change the account type", code: "ACCOUNT_TYPE_PROTECTED" }), {
            status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
        if (!["primary", "secondary", "employee"].includes(String(allowed.user_type))) {
          return new Response(JSON.stringify({ error: "Unknown account type", code: "INVALID_ACCOUNT_TYPE" }), {
            status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
      }
      if (allowed.status !== undefined) {
        const { data: statusOk, error: statusErr } = await supabaseAdmin.rpc("sec_can_manage_user", { _actor: (__authzGate as any).userId, _target: user_id, _operation: "status" });
        if (statusErr || statusOk !== true || !["active", "inactive"].includes(String(allowed.status))) {
          return new Response(JSON.stringify({ error: "You are not allowed to change this account's status", code: "STATUS_NOT_ALLOWED" }), {
            status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
      }
      allowed.updated_at = new Date().toISOString();
      const { error } = await supabaseAdmin.from("profiles").update(allowed).eq("id", user_id);
      if (error) {
        return new Response(JSON.stringify({ error: error.message }), {
          status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      // Sync user_metadata if full_name changed
      if (allowed.full_name) {
        await supabaseAdmin.auth.admin.updateUserById(user_id, {
          user_metadata: { full_name: allowed.full_name },
        });
      }
      return new Response(JSON.stringify({ success: true }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // QA-only identity replacement: both old and new address must be QA patterns.
    if (action === "replace_qa_email") {
      const newEmail = String(updates?.email || "").trim().toLowerCase();
      const { data: prof } = await supabaseAdmin.from("profiles").select("email").eq("id", user_id).single();
      if (!isQaEmail(prof?.email) || !isQaEmail(newEmail) || !newEmail.endsWith("@qa.olras.invalid")) {
        return new Response(JSON.stringify({ error: "Only QA identities can be moved to @qa.olras.invalid" }), {
          status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      const { error: aErr } = await supabaseAdmin.auth.admin.updateUserById(user_id, { email: newEmail, email_confirm: true });
      if (aErr) return new Response(JSON.stringify({ error: aErr.message }), { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } });
      await supabaseAdmin.from("profiles").update({ email: newEmail, updated_at: new Date().toISOString() }).eq("id", user_id);
      return new Response(JSON.stringify({ success: true }), { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } });
    }

    if (action === "delete") {
      // Best-effort cleanup of related rows; auth deletion cascades profiles via FK if configured.
      await supabaseAdmin.from("entity_user_access" as any).delete().eq("user_id", user_id);
      await supabaseAdmin.from("user_dynamic_roles" as any).delete().eq("user_id", user_id);
      const { error: profErr } = await supabaseAdmin.from("profiles").delete().eq("id", user_id);
      if (profErr) console.error("profile delete:", profErr.message);
      const { error: authErr } = await supabaseAdmin.auth.admin.deleteUser(user_id);
      if (authErr) {
        return new Response(JSON.stringify({ error: authErr.message }), {
          status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      return new Response(JSON.stringify({ success: true }), {
        status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify({ error: "Unknown action" }), {
      status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
