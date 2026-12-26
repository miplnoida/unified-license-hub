import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { markPublicFunction } from "../_shared/publicFunction.ts";
import { renderBrandedEmail } from "../_shared/email-layout.ts";
import { loadEmailBranding } from "../_shared/email-branding.ts";
import { loadEmailDeliveryConfig, sendEmailWithFallback } from "../_shared/email-provider.ts";
import { sessionBindingFromClaims } from "../_shared/secondFactor.ts";
import { bindingHash } from "../_shared/registrationBinding.ts";
import { resolveEmailOrigin } from "../_shared/qa-suppression.ts";
import { withinPublicLimit } from "../_shared/requestSource.ts";
import { validRegistrationEmail } from '../_shared/registrationEmailFormat.ts';

markPublicFunction('Public OTP dispatch for registration flow');

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function generateOTP(): string {
  const array = new Uint32Array(1);
  crypto.getRandomValues(array);
  return String(array[0] % 1000000).padStart(6, "0");
}

async function hashCode(code: string): Promise<string> {
  const encoder = new TextEncoder();
  const data = encoder.encode(code);
  const hashBuffer = await crypto.subtle.digest("SHA-256", data);
  const hashArray = Array.from(new Uint8Array(hashBuffer));
  return hashArray.map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );

    const requestBody = await req.json();
    const { channel = "email", purpose = "registration" } = requestBody;
    let email = requestBody.email;
    // Codes are issued only for the two journeys the app has; any other purpose is refused.
    if (purpose !== "registration" && purpose !== "login_2fa") {
      return new Response(JSON.stringify({ error: "Unsupported request" }), {
        status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Sign-in codes go only to the signed-in caller's own address, taken from
    // the verified token; a requested address is ignored.
    if (purpose === "login_2fa") {
      const authHeader = req.headers.get("Authorization") || "";
      const unauthorized = () => new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
      if (!authHeader.startsWith("Bearer ")) return unauthorized();
      const authClient = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
        global: { headers: { Authorization: authHeader } }, auth: { persistSession: false },
      });
      const { data: claimsData, error: claimsErr } = await authClient.auth.getClaims(authHeader.slice("Bearer ".length));
      const binding = claimsErr ? null : sessionBindingFromClaims(claimsData?.claims as Record<string, unknown> | undefined);
      if (!binding) return unauthorized();
      email = binding.email;
    }

    // Registration codes are stored under the normalised address, as verification reads them.
    if (typeof email === "string" && purpose !== "login_2fa") email = email.trim().toLowerCase();

    if (!email || typeof email !== "string") {
      return new Response(JSON.stringify({ error: "Email is required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (purpose === 'registration' && !validRegistrationEmail(email)) {
      return new Response(JSON.stringify({ error: 'Enter a valid email address with a recognized domain ending' }), {
        status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    // Rate limit: max 5 OTPs per email per hour
    const oneHourAgo = new Date(Date.now() - 60 * 60 * 1000).toISOString();
    const { count } = await supabaseAdmin
      .from("otp_verifications")
      .select("id", { count: "exact", head: true })
      .eq("user_email", email)
      .eq("channel", channel)
      .eq("purpose", purpose)
      .gte("created_at", oneHourAgo);

    const withinSourceLimit = purpose !== "registration" || await withinPublicLimit(supabaseAdmin, req, "registration_code", 40);
    if ((count || 0) >= 5 || !withinSourceLimit) {
      return new Response(
        // Same answer as a normal send, so the limit state of an address cannot be probed.
        JSON.stringify({ success: true, message: "Verification code sent" }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const otp = generateOTP();
    const codeHash = await hashCode(otp);
    const expiresAt = new Date(Date.now() + 10 * 60 * 1000).toISOString(); // 10 min

    // Store OTP
    const { error: insertError } = await supabaseAdmin
      .from("otp_verifications")
      .insert({
        user_email: email,
        channel,
          purpose,
        code_hash: codeHash,
        expires_at: expiresAt,
        client_binding_hash: purpose === "registration" ? await bindingHash(requestBody.client_binding) : null,
      });

    if (insertError) {
      console.error("OTP insert error:", insertError);
      return new Response(JSON.stringify({ error: "Failed to generate OTP" }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Send the OTP via Lovable transactional email (send-transactional-email).
    // We REQUIRE actual delivery success — never claim success if the email failed.
    let emailDelivered = false;
    let providerError: string | null = null;
    const providerStatus: number | null = null;

    // QA-only: @qa.olras.invalid addresses cannot receive mail. While the
    // capture switch is on, the code goes to a service-role-only mailbox that
    // only a super admin can read (qa_registration_otp_read). Expiry,
    // single-use verification and rate limiting above are unchanged.
    const isQaAddress = /^[^@\s]+@qa\.olras\.invalid$/i.test(email.trim());
    if (isQaAddress && channel === "email") {
      const { data: cfg } = await supabaseAdmin.from("qa_otp_capture_settings").select("enabled").eq("id", true).maybeSingle();
      if (!cfg?.enabled) {
        return new Response(JSON.stringify({ error: "Verification email could not be sent. Please contact support or try again later." }), { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } });
      }
      const { error: capErr } = await supabaseAdmin.from("qa_registration_otp_capture").insert({ user_email: email.trim(), purpose, code: otp, expires_at: expiresAt });
      if (capErr) {
        console.error("QA OTP capture failed");
        return new Response(JSON.stringify({ error: "Failed to generate OTP" }), { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } });
      }
      return new Response(JSON.stringify({ success: true, message: "Verification code sent" }), { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } });
    }

    if (channel === "email") {
      try {
        const purposeLabels: Record<string, string> = {
          registration: 'Registration verification',
          login_2fa: 'Sign-in verification',
          enable_2fa: 'Two-factor authentication setup',
          disable_2fa: 'Two-factor authentication removal',
        };
        const label = purposeLabels[purpose] || 'Verification';
        const subject = `Verification code | ${label}`;
        const text = `Verification code: ${otp}\n\nThis code is required to complete ${label.toLowerCase()} and is valid for 10 minutes.\n\nDo not share this code with any person. The Authority will never ask you to disclose it. If you did not request this code, no action is required.`;
        const branding = await loadEmailBranding(supabaseAdmin);
        const html = renderBrandedEmail({
          appName: branding.appName,
          logoUrl: branding.logoUrl,
          tagline: branding.tagline,
          brandColor: branding.brandColor,
          eyebrow: label,
          heading: "Verification code",
          intro: `Please enter the code below to complete ${label.toLowerCase()}. The code is valid for 10 minutes from the time of this message.`,
          code: otp,
          codeCaption: "Valid for 10 minutes",
          paragraphs: [
            "Do not share this code with any person. The Authority and its officers will never ask you to disclose it.",
            "If you did not request this code, no action is required and the code will expire automatically.",
          ],

          supportEmail: branding.supportEmail,
          supportPhone: branding.supportPhone,
          footerText: branding.footerText || undefined,
        });

        // Canonical provider routing: Resend primary, existing SMTP fallback.
        const emailConfig = await loadEmailDeliveryConfig(supabaseAdmin);
        // E4-B1: sign-in codes carry an origin like every other email.
        const otpOrigin = await resolveEmailOrigin(supabaseAdmin, { to: email, payload: { email } });
        const sendResult = await sendEmailWithFallback(emailConfig, {
          to: email,
          subject,
          text,
          html,
          origin: otpOrigin,
        });
        if (sendResult.success) {
          emailDelivered = true;
        } else {
          providerError = `Email send failed: ${sendResult.error || "unknown provider error"}`;
          console.error(providerError);
        }

      } catch (emailErr) {
        providerError = `Email send threw: ${(emailErr as Error).message}`;
        console.error(providerError);
      }
    } else {
      // Non-email channels not implemented yet
      providerError = `Channel '${channel}' is not configured for delivery`;
    }

    if (!emailDelivered) {
      return new Response(
        JSON.stringify({
          error:
            "Verification email could not be sent. Please contact support or try again later.",
          provider_status: providerStatus,
        }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    return new Response(
      JSON.stringify({ success: true, message: "Verification code sent" }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  } catch (error) {
    console.error("Send OTP error:", error);
    return new Response(JSON.stringify({ error: "Failed to send verification code" }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
