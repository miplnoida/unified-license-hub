import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { markPublicFunction } from "../_shared/publicFunction.ts";
import { bindingAccepts, bindingHash } from "../_shared/registrationBinding.ts";
import { validRegistrationEmail } from '../_shared/registrationEmailFormat.ts';
import { recordSecondFactor, sessionBindingFromClaims, type SessionBinding } from "../_shared/secondFactor.ts";
markPublicFunction('Public OTP verification for registration flow');

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

async function hashCode(code: string): Promise<string> {
  const encoder = new TextEncoder();
  const data = encoder.encode(code);
  const hashBuffer = await crypto.subtle.digest("SHA-256", data);
  const hashArray = Array.from(new Uint8Array(hashBuffer));
  return hashArray.map((b) => b.toString(16).padStart(2, "0")).join("");
}

// One wording for every refusal, so the state of an address or its code cannot be read from the answer.
const GENERIC_CODE_ERROR = "That code could not be verified. Check it and try again, or request a new code.";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );

    const { email, code, channel = "email", purpose = "registration", checkOnly = false, freshForUploads = false, client_binding } = await req.json();
    const presentedBinding = purpose === "registration" ? await bindingHash(client_binding) : null;

    // Sign-in codes are bound to the caller's own session: the email and the
    // session come from the verified token, never from the request.
    let binding: SessionBinding | null = null;
    if (purpose === "login_2fa") {
      const authHeader = req.headers.get("Authorization") || "";
      const refuse = (status: number, error: string) => new Response(JSON.stringify({ error, verified: false }), {
        status, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
      if (!authHeader.startsWith("Bearer ")) return refuse(401, "Unauthorized");
      if (checkOnly) return refuse(400, "Not available for sign-in codes");
      const authClient = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
        global: { headers: { Authorization: authHeader } }, auth: { persistSession: false },
      });
      const { data: claimsData, error: claimsErr } = await authClient.auth.getClaims(authHeader.slice("Bearer ".length));
      binding = claimsErr ? null : sessionBindingFromClaims(claimsData?.claims as Record<string, unknown> | undefined);
      if (!binding) return refuse(401, "Unauthorized");
      if (!code) return refuse(400, "Code is required");
    }

    if (!binding && (!email || (!checkOnly && !code))) {
      return new Response(JSON.stringify({ error: checkOnly ? "Email is required" : "Email and code are required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const normalizedEmail = binding ? binding.email : String(email).trim().toLowerCase();

    if (!binding && !validRegistrationEmail(email)) {
      return new Response(JSON.stringify({ error: GENERIC_CODE_ERROR, verified: false }), {
        status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    if (checkOnly) {
      // The status lookup exists for the registration journey only, where it is answered solely
      // for the browser that asked for the code.
      if (purpose !== "registration") {
        return new Response(JSON.stringify({ verified: false }), {
          status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      let verifiedQuery = supabaseAdmin
        .from("otp_verifications")
        .select("id, client_binding_hash")
        .eq("user_email", normalizedEmail)
        .eq("channel", channel)
        .eq("purpose", purpose)
        .not("verified_at", "is", null)
        .order("created_at", { ascending: false })
        .limit(10);
      // Only a verification from the last 24 hours counts, the same window registration itself applies,
      // so this lookup cannot be used to learn an address's older verification history.
      void freshForUploads;
      verifiedQuery = verifiedQuery.gte('verified_at', new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString());
      const { data: verifiedRecords, error: checkError } = await verifiedQuery;

      if (checkError) {
        console.error("OTP verification check error:", checkError);
        return new Response(JSON.stringify({ verified: false }), {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const usable = (verifiedRecords ?? []).some((r: { client_binding_hash?: string | null }) =>
        purpose !== "registration" || bindingAccepts(r.client_binding_hash, presentedBinding));
      return new Response(JSON.stringify({ verified: usable, ...(usable ? { account_exists: await hasAccount(supabaseAdmin, normalizedEmail) } : {}) }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Get the most recent non-expired, non-verified OTP
    const { data: otpRecords, error: fetchError } = await supabaseAdmin
      .from("otp_verifications")
      .select("*")
      .eq("user_email", normalizedEmail)
      .eq("channel", channel)
      .eq("purpose", purpose)
      .is("verified_at", null)
      .gte("expires_at", new Date().toISOString())
      .order("created_at", { ascending: false })
      .limit(1);

    if (fetchError || !otpRecords || otpRecords.length === 0) {
      return new Response(
        JSON.stringify({ error: GENERIC_CODE_ERROR, verified: false }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const otp = otpRecords[0];

    // Check max attempts
    if (otp.attempts >= otp.max_attempts) {
      return new Response(
        JSON.stringify({ error: GENERIC_CODE_ERROR, verified: false }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // A registration code is only accepted from the browser that asked for it. A request from
    // anywhere else is refused before it can use up the real requester's attempts.
    if (purpose === "registration" && !bindingAccepts(otp.client_binding_hash, presentedBinding)) {
      return new Response(
        JSON.stringify({ error: GENERIC_CODE_ERROR, verified: false }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Increment attempts
    await supabaseAdmin
      .from("otp_verifications")
      .update({ attempts: otp.attempts + 1 })
      .eq("id", otp.id);

    // Verify code
    const inputHash = await hashCode(code);
    if (inputHash !== otp.code_hash) {
      return new Response(
        JSON.stringify({
          error: GENERIC_CODE_ERROR,
          verified: false,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Mark as verified. The update claims the code: a second request racing
    // on the same code finds it already used.
    const { data: claimed } = await supabaseAdmin
      .from("otp_verifications")
      .update({ verified_at: new Date().toISOString() })
      .eq("id", otp.id)
      .is("verified_at", null)
      .select("id");
    if (!claimed?.length) {
      return new Response(
        JSON.stringify({ error: "This code has already been used. Please request a new one.", verified: false }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (binding) {
      const stored = await recordSecondFactor((fn, args) => supabaseAdmin.rpc(fn, args), binding, otp.id);
      if (!stored) {
        return new Response(
          JSON.stringify({ error: "Verification could not be completed for this session. Please sign in again.", verified: false }),
          { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
    }

    return new Response(
      // Said only to the person who has just entered the code from this address's mailbox.
      JSON.stringify({ verified: true, message: "Verification successful", ...(binding ? {} : { account_exists: await hasAccount(supabaseAdmin, normalizedEmail) }) }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Verify OTP error:", error);
    return new Response(JSON.stringify({ error: GENERIC_CODE_ERROR, verified: false }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});

// deno-lint-ignore no-explicit-any
async function hasAccount(admin: any, email: string): Promise<boolean> {
  const { data } = await admin.rpc("check_primary_user_email_exists", { p_email: email });
  return data === true;
}
