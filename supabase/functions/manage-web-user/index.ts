import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireUserPermission } from "../_shared/authz.ts";
import { isQaEmail } from "../_shared/qa-suppression.ts";
import { deleteWebUser, type Refusal } from "./deleteAccount.ts";
import { emailChangeDecision, presentationEmailChangeAllowed } from "./emailChange.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  // The permission checked is the one the screen action carries: Delete needs
  // user_management.delete, every other action user_management.edit.
  let __requestedAction = "";
  try { __requestedAction = String((await req.clone().json())?.action ?? ""); } catch { /* body validated below */ }
  const __authzGate = await requireUserPermission(req, "user_management", __requestedAction === "delete" ? "delete" : "edit");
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
    // S4 (DEF-E4-02): authority no longer comes from the profile's role label; it comes from
    // the permission gate above plus the target check below.

    const { action, user_id, updates } = await req.json();
    if (!user_id || !action) {
      return new Response(JSON.stringify({ error: "user_id and action are required" }), {
        status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const json = (body: unknown, status = 200) =>
      new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });
    const notManageable = () => json({ error: "You are not allowed to manage this account", code: "TARGET_NOT_MANAGEABLE" }, 403);

    const { data: targetProfile } = await supabaseAdmin.from("profiles").select("id, licensee_id, status").eq("id", user_id).maybeSingle();

    // S4 (DEF-E4-02): the target account must be one the caller may manage
    // (not a privileged account, not the caller, inside the caller's regulator scope).
    // A repeated Delete after the profile is already gone is authorised separately below.
    if (targetProfile || action !== "delete") {
      const { data: manageable, error: manageErr } = await supabaseAdmin.rpc("sec_can_manage_user", { _actor: caller.id, _target: user_id, _operation: action === "delete" ? "delete" : "edit" });
      if (manageErr || manageable !== true) return notManageable();
    }

    if (action === "update") {
      const allowed: Record<string, any> = {};
      const fields = ["full_name", "username", "position", "gender", "user_type", "status"];
      for (const f of fields) {
        if (updates && updates[f] !== undefined) allowed[f] = updates[f];
      }
      // A status change made here must behave exactly like Activate/Deactivate:
      // same authority, and the sign-in block changes together with the label.
      if (allowed.status !== undefined) {
        if (allowed.status !== "active" && allowed.status !== "inactive") {
          return json({ error: "status must be active or inactive" }, 400);
        }
        if (allowed.status !== targetProfile?.status) {
          const { data: mayToggle, error: toggleErr } = await supabaseAdmin.rpc("sec_can_manage_user", { _actor: caller.id, _target: user_id, _operation: "status" });
          if (toggleErr || mayToggle !== true) return notManageable();
          const { error: banErr } = await supabaseAdmin.auth.admin.updateUserById(user_id, {
            ban_duration: allowed.status === "inactive" ? "876600h" : "none",
          });
          if (banErr) return json({ error: "The account status could not be changed. Nothing was saved." }, 400);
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

    // Replace the sign-in address of a managed account. The old address stops working
    // for sign-in because the same account now carries only the new one.
    if (action === "change_email") {
      const { data: prof } = await supabaseAdmin.from("profiles").select("email").eq("id", user_id).maybeSingle();
      if (!prof) return json({ error: "Account not found" }, 404);
      const [{ data: qa, error: qaErr }, { data: isSuper, error: superErr }] = await Promise.all([
        supabaseAdmin.from("qa_identity_registry").select("user_id, matched_email").eq("user_id", user_id).maybeSingle(),
        supabaseAdmin.rpc("is_super_admin", { _user_id: caller.id }),
      ]);
      const authority = { userId: user_id, licenseeId: targetProfile?.licensee_id ?? null, registeredQa: !qaErr && !!qa, superAdmin: !superErr && isSuper === true };
      const decision = emailChangeDecision(prof.email, updates?.email, isQaEmail, authority);
      if (!decision.ok) return json({ error: decision.error, code: decision.code }, 400);
      const presentationChange = presentationEmailChangeAllowed(prof.email, decision.email, authority);
      // Protect address-only notifications before sign-in changes. The original
      // reserved address remains suppressed by its pattern during the move.
      if (presentationChange) {
        const { data: held, error: holdErr } = await supabaseAdmin.from("qa_identity_registry")
          .update({ matched_email: decision.email }).eq("user_id", user_id).select("user_id").maybeSingle();
        if (holdErr || !held) return json({ error: "Email suppression could not be preserved. Nothing was changed.", code: "QA_HOLD_FAILED" }, 400);
      }
      const restoreQaAddress = async () => {
        if (presentationChange) await supabaseAdmin.from("qa_identity_registry")
          .update({ matched_email: qa!.matched_email }).eq("user_id", user_id);
      };
      const { error: aErr } = await supabaseAdmin.auth.admin.updateUserById(user_id, { email: decision.email, email_confirm: true });
      if (aErr) {
        await restoreQaAddress();
        const taken = /already|registered|exists|duplicate/i.test(aErr.message || "");
        return json({ error: taken ? "Another account already uses this email address." : "The email could not be changed. Nothing was saved.", code: taken ? "EMAIL_IN_USE" : "EMAIL_CHANGE_FAILED" }, 400);
      }
      const { error: pErr } = await supabaseAdmin.from("profiles").update({ email: decision.email, updated_at: new Date().toISOString() }).eq("id", user_id);
      if (pErr) {
        // Keep sign-in and profile in step: put the sign-in address back.
        const { error: restoreErr } = await supabaseAdmin.auth.admin.updateUserById(user_id, { email: prof.email, email_confirm: true });
        // If restoring sign-in fails, keep suppression of the new address.
        if (!restoreErr) await restoreQaAddress();
        return json({ error: "The email could not be changed. Nothing was saved.", code: "EMAIL_CHANGE_FAILED" }, 400);
      }
      await supabaseAdmin.from("audit_logs").insert({ user_id: caller.id, action: "account_email_changed", entity_type: "profile", entity_id: user_id } as any).then(() => {}, () => {});
      return json({ success: true, email: decision.email });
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
      const PRIMARY_ROLE = async () => {
        const { data, error } = await supabaseAdmin.from("entity_membership_roles").select("id").eq("is_primary_representative", true);
        if (error) throw new Error(error.message);
        return ((data ?? []) as Array<{ id: string }>).map((r) => r.id);
      };
      const openMemberships = async () => {
        const { data, error } = await supabaseAdmin.from("entity_user_memberships")
          .select("id, entity_id, membership_role_id, status, effective_to").eq("user_id", user_id)
          .in("status", ["REQUESTED", "PENDING_VERIFICATION", "VERIFIED", "APPROVED"]);
        if (error) throw new Error(error.message);
        return (data ?? []) as Array<{ id: string; entity_id: string; membership_role_id: string; status: string; effective_to: string | null }>;
      };
      const count = async (table: string, column: string) => {
        const { count: n, error } = await supabaseAdmin.from(table).select("*", { count: "exact", head: true }).eq(column, user_id);
        if (error) throw new Error(error.message);
        return n ?? 0;
      };

      // Authority for a repeated Delete, when the profile no longer exists.
      if (!targetProfile) {
        const [{ data: mayDelete }, { data: isSuper }] = await Promise.all([
          supabaseAdmin.rpc("has_permission", { _user_id: caller.id, _module: "user_management", _action: "delete" }),
          supabaseAdmin.rpc("is_super_admin", { _user_id: caller.id }),
        ]);
        if (mayDelete !== true || caller.id === user_id) return notManageable();
        if (isSuper !== true) {
          let entities: string[];
          try {
            entities = [...new Set((await openMemberships()).map((m) => m.entity_id))];
          } catch {
            return notManageable();
          }
          const { data: authLookup } = await supabaseAdmin.auth.admin.getUserById(user_id);
          // A sign-in without a profile, or leftovers the caller does not fully cover: Super Administrator only.
          if (authLookup?.user) return notManageable();
          for (const entityId of entities) {
            const { data: covers, error: coverErr } = await supabaseAdmin.rpc("sec_actor_covers_entity", { _actor: caller.id, _entity_id: entityId });
            if (coverErr || covers !== true) return notManageable();
          }
        }
      }

      const outcome = await deleteWebUser({
        signInExists: async () => {
          const { data, error } = await supabaseAdmin.auth.admin.getUserById(user_id);
          if (error && !/not found/i.test(error.message)) throw new Error(error.message);
          return !!data?.user;
        },
        preflight: async (): Promise<Refusal | null> => {
          // One Primary User per institution: the holder is changed only through the replacement process.
          const primaryRoles = await PRIMARY_ROLE();
          const { data: links, error: linkErr } = await supabaseAdmin.from("entity_user_access")
            .select("id").eq("user_id", user_id).eq("access_type", "primary_user").eq("is_active", true);
          if (linkErr) throw new Error(linkErr.message);
          const now = Date.now();
          const holdsPrimary = (links ?? []).length > 0 || (await openMemberships()).some((m) =>
            m.status === "APPROVED" && primaryRoles.includes(m.membership_role_id) &&
            (!m.effective_to || new Date(m.effective_to).getTime() > now));
          if (holdsPrimary) {
            return { code: "PRIMARY_USER_HOLDER", message: "This account is the institution's Primary User. Use the Primary User change process first. Nothing was changed." };
          }
          // Records that would be removed together with the sign-in are never deleted this way.
          const owned = (await Promise.all([
            count("applications", "applicant_id"),
            count("registrations", "user_id"),
            count("registration_form_submissions", "user_id"),
          ])).reduce((a, b) => a + b, 0);
          if (owned > 0) {
            return { code: "HAS_BUSINESS_RECORDS", message: "This account owns applications or registrations, which deleting it would remove. Nothing was changed. Deactivate the account instead." };
          }
          return null;
        },
        removeSignIn: async () => {
          const { error } = await supabaseAdmin.auth.admin.deleteUser(user_id);
          if (error && !/not found/i.test(error.message)) throw new Error(error.message);
        },
        cleanup: [
          {
            stage: "revoke_memberships",
            run: async () => {
              const { error } = await supabaseAdmin.from("entity_user_memberships")
                .update({ status: "REVOKED", revoked_at: new Date().toISOString(), revoked_by: caller.id, revocation_reason: "Account deleted" })
                .eq("user_id", user_id).in("status", ["REQUESTED", "PENDING_VERIFICATION", "VERIFIED", "APPROVED"]);
              if (error) throw new Error(error.message);
            },
          },
          {
            stage: "remove_role_grants",
            run: async () => {
              const { error } = await supabaseAdmin.from("sec_user_roles").delete().eq("user_id", user_id);
              if (error) throw new Error(error.message);
            },
          },
        ],
        leftovers: async () => {
          const [profile, links, dynamicRoles, roleGrants, memberships] = await Promise.all([
            count("profiles", "id"),
            count("entity_user_access", "user_id"),
            count("user_dynamic_roles", "user_id"),
            count("sec_user_roles", "user_id"),
            openMemberships().then((m) => m.length),
          ]);
          const left: string[] = [];
          if (profile) left.push("account profile");
          if (links) left.push("institution links");
          if (dynamicRoles) left.push("roles");
          if (roleGrants) left.push("role grants");
          if (memberships) left.push("open memberships");
          return left;
        },
      });

      if (outcome.ok) return json({ success: true, state: outcome.state, message: outcome.message, completed: outcome.completed });
      // Refusals and failures are reported in the body so the screen can show the reason.
      return json({ error: outcome.message, code: outcome.code, state: outcome.state, stage: outcome.stage, retryable: outcome.retryable, completed: outcome.completed });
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
