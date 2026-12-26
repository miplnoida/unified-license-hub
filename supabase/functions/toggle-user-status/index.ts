import { logComplianceAudit } from "../_shared/audit.ts";
import { sealedOrPlain } from "../_shared/passwordSeal.ts";
import { passwordSetupLink } from "../_shared/passwordSetupLink.ts";
import { passwordResetEmail, passwordResetEmailRequest, resetEmailAccepted } from "./resetEmail.ts";
import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireUserPermission } from "../_shared/authz.ts";
import { isQaEmail } from "../_shared/qa-suppression.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

/** A password no person ever sees: 32 random bytes plus every character class the policy asks for. */
function unknowablePassword(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("") + "Aa1!";
}

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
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

    const body = await req.json();
    const { user_id, status, action, new_password } = body;

    if (!user_id) {
      return new Response(JSON.stringify({ error: "user_id is required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // S4 (DEF-E4-02): the target account must be one the caller may manage
    // (not a privileged account, not the caller, inside the caller's regulator scope).
    {
      const { data: manageable, error: manageErr } = await supabaseAdmin.rpc("sec_can_manage_user", { _actor: (__authzGate as any).userId, _target: user_id, _operation: action === "reset_password" ? "reset_password" : "status" });
      if (manageErr || manageable !== true) {
        return new Response(JSON.stringify({ error: "You are not allowed to manage this account", code: "TARGET_NOT_MANAGEABLE" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    // Handle password reset action
    if (action === "reset_password" && new_password) {
      // Who the account belongs to decides which password is applied.
      const { data: profile } = await supabaseAdmin
        .from("profiles")
        .select("email, full_name")
        .eq("id", user_id)
        .single();
      // The staff member must never know a working password for someone else's account:
      // the password in the request is discarded and replaced by one nobody sees; the account
      // holder sets their own through the one-time link. Only test identities, which have no
      // mailbox to receive a link, keep the staff-set temporary password (forced change applies).
      // A test identity is one recorded in the server-only registry AND on a reserved domain that
      // can never deliver mail; a look-alike address on a real domain is treated as a real account.
      let qaIdentity = false;
      if (profile?.email && isQaEmail(profile.email) && /@(qa\.olras\.invalid|example\.com)$/i.test(profile.email.trim())) {
        const { data: registered } = await supabaseAdmin
          .from("qa_identity_registry").select("user_id").eq("user_id", user_id).maybeSingle();
        // The sign-in address itself (not just the editable profile copy) must be the reserved one.
        const { data: authUser } = await supabaseAdmin.auth.admin.getUserById(user_id);
        const signInEmail = (authUser?.user?.email || "").trim();
        qaIdentity = !!registered && isQaEmail(signInEmail) && /@(qa\.olras\.invalid|example\.com)$/i.test(signInEmail);
      }
      const appliedPassword = qaIdentity ? new_password : unknowablePassword();
      if (!qaIdentity) {
        const { data: within, error: limitError } = await supabaseAdmin
          .rpc("public_request_allowed", { _bucket: "staff_password_reset", _source: String(user_id), _max: 5 });
        if (limitError || within !== true) {
          return new Response(JSON.stringify({ error: "Several reset links were already sent to this person in the last hour. Please try again later." }), {
            status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
      }

      const { error: resetError } = await supabaseAdmin.auth.admin.updateUserById(
        user_id,
        { password: await sealedOrPlain(appliedPassword) }
      );

      if (resetError) {
        return new Response(JSON.stringify({ error: resetError.message }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      // Set force_password_change flag
      await supabaseAdmin
        .from("profiles")
        .update({ force_password_change: true, updated_at: new Date().toISOString() })
        .eq("id", user_id);

      // Try to send notification email via send-notification function
      // QA identities: never send the temporary password by email (E3 QA safety).
      if (qaIdentity) {
        return new Response(JSON.stringify({ success: true, message: "Password reset. QA identity: no email sent." }), {
          status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      let emailAccepted = false;
      if (profile?.email) {
        try {
          // Insert a notification record
          await supabaseAdmin.from("notifications").insert({
            user_id,
            title: "Password Reset",
            message: `Your password has been reset by an administrator. Use the link sent to your email address to set a new password.`,
            type: "system",
          });

          // Try to invoke send-notification edge function for email
          const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
          const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
          
          const link = await passwordSetupLink(supabaseAdmin, profile.email);
          if (!link) throw new Error('RESET_LINK_UNAVAILABLE');
          const emailContent = await passwordResetEmail(supabaseAdmin, profile.full_name || 'User', profile.email, link);
          emailAccepted = await resetEmailAccepted(() => fetch(`${supabaseUrl}/functions/v1/send-notification`, {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              "Authorization": `Bearer ${serviceKey}`,
            },
            body: JSON.stringify(passwordResetEmailRequest(profile.email, (__authzGate as any).userId, emailContent)),
          }));
        } catch (_emailErr) {
          // Email sending is best-effort; don't fail the reset
          console.error("Failed to send reset email:", _emailErr);
        }
      }

      await logComplianceAudit(supabaseAdmin, {
        actorId: (__authzGate as any).userId, actionType: 'NOTIFICATION_SENT', objectType: 'account_setup_email', objectId: String(user_id),
        afterValue: { outcome: emailAccepted ? 'accepted' : 'not_sent' }, metadata: { function: 'toggle-user-status', reason: 'staff_password_reset' },
      });

      return new Response(JSON.stringify({ success: true, reset_email: { status: emailAccepted ? 'accepted' : 'not_sent' }, message: emailAccepted ? "Password reset. The reset-link email was accepted for sending." : "Password reset, but the reset-link email was not sent. Request a new link using Forgot password, or contact your administrator." }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Handle status toggle
    if (!status) {
      return new Response(JSON.stringify({ error: "status is required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (status !== "active" && status !== "inactive") {
      return new Response(JSON.stringify({ error: "status must be active or inactive" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // The sign-in block changes first: if it cannot be applied, the label is
    // not changed either, so "inactive" never shows on an account that can still sign in.
    const { error: banError } = await supabaseAdmin.auth.admin.updateUserById(user_id, {
      ban_duration: status === "inactive" ? "876600h" : "none",
    });
    if (banError) {
      return new Response(JSON.stringify({ error: "The account status could not be changed. Nothing was saved." }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { error } = await supabaseAdmin
      .from("profiles")
      .update({ status, updated_at: new Date().toISOString() })
      .eq("id", user_id);

    if (error) {
      return new Response(JSON.stringify({ error: error.message }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify({ success: true }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: (error as Error).message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
