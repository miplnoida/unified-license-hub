import { logComplianceAudit } from "../_shared/audit.ts";
import { sealPassword } from "../_shared/passwordSeal.ts";
import { keepsStaffPassword, unknowablePassword } from "../_shared/startingPassword.ts";
import { passwordSetupLink } from "../_shared/passwordSetupLink.ts";
import { accountSetupEmail, ACCOUNT_SETUP_SUBJECT } from "../_shared/accountSetupEmail.ts";
import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireUserPermission } from "../_shared/authz.ts";
import { secondPrimaryRefusal, PRIMARY_USER_EXISTS_MESSAGE } from "./primaryUserRule.ts";
import { requestSetupEmail, type SetupEmailOutcome } from "./setupEmail.ts";
import { matchPendingAddUserRequest, roleForNewSecondaryUser, type MembershipRoleRow, type PendingAddUserRequest } from "./pendingAccessRequest.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  // Authorization gate. This MUST sit outside the OPTIONS branch — a previous
  // revision nested it after the preflight `return`, leaving the function
  // effectively ungated.
  const __authzGate = await requireUserPermission(req, "user_management", "create");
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

    const { email, password, full_name, user_type, entity_name, role, licensee_id, role_id, role_ids, gender, username, regulator_id } = await req.json();

    let setupEmail: SetupEmailOutcome = { status: 'not_requested' };

    // Normalize role_ids: accept array (preferred) or single role_id (back-compat)
    const dynamicRoleIds: string[] = Array.isArray(role_ids) && role_ids.length > 0
      ? role_ids.filter((x: any) => typeof x === 'string' && x.length > 0)
      : (role_id ? [role_id] : []);
    const primaryRoleId: string | null = dynamicRoleIds[0] || null;

    // The person sets their own password from the emailed link; what staff type is used only for test addresses.
    const staffPassword = keepsStaffPassword(email);
    if (!email || !full_name || (staffPassword && !password)) {
      return new Response(JSON.stringify({ error: "Missing required fields" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // S3 (DEF-E4-01): the caller must be allowed to grant every requested role, decided by the
    // same database rule as the Edit roles command, before any account is created.
    const callerId = (__authzGate as any).userId as string;
    const { data: callerIsSuper } = await supabaseAdmin.rpc("is_super_admin", { _user_id: callerId });
    for (const rid of dynamicRoleIds) {
      const { data: grantable, error: grantErr } = await supabaseAdmin.rpc("sec_can_grant_role", { _actor: callerId, _role_id: rid });
      if (grantErr || grantable !== true) {
        return new Response(JSON.stringify({ error: "You are not allowed to assign one of the selected roles", code: "ROLE_NOT_GRANTABLE" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }
    // S3: staff accounts. Under strict scope a non-Super-Administrator must place the new
    // employee in one of their own regulators; the value is stamped on the profile below.
    if (user_type === 'employee' && callerIsSuper !== true) {
      const { data: covered, error: covErr } = await supabaseAdmin.rpc("sec_actor_covers_regulators", { _actor: callerId, _regulators: regulator_id ? [regulator_id] : [] });
      if (covErr || covered !== true) {
        return new Response(JSON.stringify({ error: "Choose a regulator inside your own scope for this employee", code: "REGULATOR_OUT_OF_SCOPE" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }
    // An institution account may be created only for an institution whose regulators the caller
    // covers in full (all-regulators rule); otherwise Super Administrator only.
    if (licensee_id && callerIsSuper !== true) {
      const { data: covered, error: covErr } = await supabaseAdmin.rpc("sec_actor_covers_entity", { _actor: callerId, _entity_id: licensee_id });
      if (covErr || covered !== true) {
        return new Response(JSON.stringify({ error: "This institution is outside your regulator scope", code: "ENTITY_OUT_OF_SCOPE" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    // Determine the auth role (app_role enum) for the new user.
    // SAFETY: When a dynamic role_id is provided, do NOT inherit elevated
    // privileges from the role's system_role mapping. Module-level access
    // is enforced separately via the role_id + dynamic permissions system.
    // Only assign privileged app_roles when the caller explicitly passes
    // a `role` (e.g., for system-managed accounts like licensee users).
    let effectiveRole = role;

    if (!effectiveRole) {
      if (primaryRoleId) {
        // Use the dynamic role's own system_role mapping (e.g. Applicant → 'applicant',
        // Regulated Entity User → 'licensee_primary'). Only fall back to the safe
        // 'analyst' baseline if the role row has no system_role configured.
        const { data: primaryRoleRow } = await supabaseAdmin
          .from("roles")
          .select("system_role")
          .eq("id", primaryRoleId)
          .maybeSingle();
        const mapped = (primaryRoleRow as any)?.system_role;
        effectiveRole = (typeof mapped === 'string' && mapped.trim().length > 0)
          ? mapped.trim()
          : 'analyst';
      } else if (user_type === 'primary' || user_type === 'secondary') {
        // Licensee tenant users only.
        effectiveRole = user_type === 'primary' ? 'licensee_primary' : 'licensee_secondary';
      } else if (user_type === 'employee') {
        // Internal/admin/regulator employee — safe baseline; permissions via user_dynamic_roles.
        effectiveRole = 'analyst';
      } else {
        return new Response(JSON.stringify({ error: "A role must be selected" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    // A staff sign-in level named directly in the request is honoured only when one of the selected
    // roles (each already checked as grantable by this caller) maps to it. Otherwise only a Super
    // Administrator may set it, so "may create users" never becomes "may hand out staff powers".
    {
      const EXTERNAL_LEVELS = new Set(["applicant", "pre_licensee", "licensee_primary", "licensee_secondary"]);
      if (role && callerIsSuper !== true && !EXTERNAL_LEVELS.has(String(role))) {
        const { data: mappedRows } = dynamicRoleIds.length
          ? await supabaseAdmin.from("roles").select("system_role").in("id", dynamicRoleIds)
          : { data: [] as { system_role: string | null }[] };
        const backed = (mappedRows ?? []).some((r: { system_role: string | null }) => String(r?.system_role ?? "") === String(role));
        if (!backed) {
          return new Response(JSON.stringify({ error: "You are not allowed to create an account at this level", code: "LEVEL_NOT_GRANTABLE" }), {
            status: 403,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
      }
    }

    // Guard: prevent the legacy bug where Employee Management sent user_type='primary'
    // without a licensee_id, accidentally creating a licensee_primary auth role.
    if ((user_type === 'primary' || user_type === 'secondary') && !licensee_id) {
      return new Response(JSON.stringify({
        error: "Primary/Secondary user_type requires a licensee_id (entity). For internal employees, use user_type='employee'.",
      }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Guard: if dynamic role(s) provided but caller passed elevated `role`,
    // downgrade unless ALL provided dynamic roles are built-in system roles.
    if (primaryRoleId && (effectiveRole === 'admin' || effectiveRole === 'super_admin')) {
      const { data: roleRows } = await supabaseAdmin
        .from("roles")
        .select("id, is_system")
        .in("id", dynamicRoleIds);
      const allSystem = (roleRows || []).length === dynamicRoleIds.length
        && (roleRows || []).every((r: any) => r.is_system);
      if (!allSystem) {
        effectiveRole = 'analyst';
      }
    }

    // The built-in supervisor level is granted only by someone the role rule allows to grant a supervisor role.
    if (callerIsSuper !== true && String(effectiveRole) === "supervisor") {
      const { data: supervisorRoles } = await supabaseAdmin.from("roles").select("id").eq("system_role", "supervisor");
      let mayGrantSupervisor = false;
      for (const candidate of supervisorRoles ?? []) {
        const { data: ok, error: okErr } = await supabaseAdmin.rpc("sec_can_grant_role", { _actor: callerId, _role_id: (candidate as { id: string }).id });
        if (!okErr && ok === true) { mayGrantSupervisor = true; break; }
      }
      if (!mayGrantSupervisor) {
        return new Response(JSON.stringify({ error: "You are not allowed to assign the supervisor role", code: "ROLE_NOT_GRANTABLE" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    // S3 (DEF-E4-01): the built-in sign-in level can never exceed what the caller may grant.
    if (callerIsSuper !== true && ["admin", "super_admin", "developer"].includes(String(effectiveRole))) {
      return new Response(JSON.stringify({ error: "Only a Super Administrator can create an account at this level", code: "LEVEL_NOT_GRANTABLE" }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // DEF-E4-26: one active Primary User per institution. A second one is refused before any
    // account exists; changing the Primary User goes through the replacement process.
    if (user_type === 'primary' && licensee_id) {
      // Same routine as the staff notice and the Create Primary User button.
      const { data: primaryStatus, error: primaryStatusError } = await supabaseAdmin
        .rpc('entity_primary_user_status_internal', { _entity_id: licensee_id });
      const refusal = secondPrimaryRefusal(user_type, primaryStatusError ? null : primaryStatus);
      if (refusal) {
        return new Response(JSON.stringify(refusal), {
          status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    // One user manager cannot use account creation to send set-up emails without limit.
    {
      const { data: within, error: limitError } = await supabaseAdmin
        .rpc("public_request_allowed", { _bucket: "account_setup", _source: callerId, _max: 60 });
      if (limitError || within !== true) {
        return new Response(JSON.stringify({ error: "You have created many accounts in the last hour. Please continue later.", code: "TRY_LATER" }), {
          status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    // Create the auth user with metadata
    const { data: userData, error: createError } = await supabaseAdmin.auth.admin.createUser({
      email,
      password: await sealPassword(staffPassword ? password : unknowablePassword()),
      email_confirm: true,
      // S12 (DEF-E4-11): server-only marker; the sign-up routine honours role and account
      // type only for accounts carrying it. A public sign-up cannot set this field.
      app_metadata: { olras_provisioned: true },
      user_metadata: {
        full_name,
        user_type: user_type || "primary",
        entity_name: entity_name || "",
        role: effectiveRole,
      },
    });

    if (createError) {
      return new Response(JSON.stringify({ error: createError.message }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    let completedAccessRequest: { reference: string; role_label: string } | null = null;
    // Update profile with additional fields
    if (userData.user) {
      const isEntityWebUser = (user_type === 'primary' || user_type === 'secondary') && !!licensee_id;
      // Set when this creation completes an approved add-user request (reported to the screen).

      // The profile's role link and the compatibility mirror point at the older role list; roles
      // that exist only in the current list (Finance Officer and the other newer staff roles)
      // are held in `sec_user_roles` alone. Sending such a role here used to fail the whole
      // profile update, leaving a staff account without its account type, regulator or the
      // forced password change.
      const { data: legacyRoleRows } = dynamicRoleIds.length
        ? await supabaseAdmin.from("roles").select("id").in("id", dynamicRoleIds)
        : { data: [] as { id: string }[] };
      const legacyRoleIds = new Set(((legacyRoleRows as { id: string }[] | null) ?? []).map((r) => r.id));
      const profileRoleId = dynamicRoleIds.find((rid) => legacyRoleIds.has(rid)) ?? null;

      const updates: Record<string, any> = { force_password_change: true };
      if (profileRoleId) updates.role_id = profileRoleId;
      if (gender) updates.gender = gender;
      if (licensee_id) updates.licensee_id = licensee_id;
      if (user_type === 'employee' && regulator_id) updates.regulator_id = regulator_id;
      // DEF-E4-20 (S12 follow-up): the sign-up routine gives every new account the safe
      // public default, because the server-only marker is written after the account row
      // exists. The trusted account type and role label are therefore stamped here, with
      // service rights, after the caller has passed the authorization gate above.
      const APP_ROLES = ['super_admin', 'admin', 'supervisor', 'licensing_officer', 'analyst', 'applicant',
        'developer', 'pre_licensee', 'licensee_primary', 'licensee_secondary', 'legal_compliance'];
      const EXTERNAL_ROLES = ['applicant', 'pre_licensee', 'licensee_primary', 'licensee_secondary'];
      const requestedLabel = String(effectiveRole);
      updates.user_type = ['primary', 'secondary', 'employee'].includes(String(user_type)) ? user_type : 'primary';
      updates.role = APP_ROLES.includes(requestedLabel) && !EXTERNAL_ROLES.includes(requestedLabel)
        ? requestedLabel
        : (requestedLabel === 'pre_licensee' ? 'pre_licensee' : 'applicant');
      // Entity web users must carry their portal role on the profile row; the
      // signup trigger's safe default would otherwise label them "applicant".
      if (isEntityWebUser) {
        updates.role = user_type === 'primary' ? 'licensee_primary' : 'licensee_secondary';
      }

      const { error: updateError } = await supabaseAdmin
        .from("profiles")
        .update(updates)
        .eq("id", userData.user.id);

      if (updateError) {
        // Never leave an account that skipped the forced password change or carries the wrong
        // account type: remove the account just created and report the failure.
        console.error("Failed to update profile:", updateError.message);
        const { error: removeError } = await supabaseAdmin.auth.admin.deleteUser(userData.user.id);
        if (removeError) console.error("Failed to remove the incomplete account:", removeError.message);
        return new Response(JSON.stringify({
          error: "The account could not be set up, so it was not created. Please try again.",
          code: "ACCOUNT_SETUP_FAILED",
        }), { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } });
      }

      // Provision the entity link. Returns/portal server-side rules read
      // `entity_user_memberships` (capabilities) and `entity_user_access`
      // (read access) — without these rows the user can sign in but cannot
      // see or file anything for the entity.
      if (isEntityWebUser) {
        try {
          const nowIso = new Date().toISOString();

          // DEF-E4-26: the link is written first. The database allows one active Primary link
          // per institution, so of two simultaneous Primary creations only one passes this point.
          const { error: accessError } = await supabaseAdmin
            .from('entity_user_access')
            .insert({
              user_id: userData.user.id,
              entity_id: licensee_id,
              access_type: user_type === 'primary' ? 'primary_user' : 'secondary_contact',
              is_active: true,
            });
          if (accessError) throw accessError;

          const { data: roleRows, error: roleRowsError } = await supabaseAdmin
            .from('entity_membership_roles')
            .select('id, key, label, is_active, is_primary_representative');
          if (roleRowsError) throw roleRowsError;
          const membershipRoles = (roleRows ?? []) as MembershipRoleRow[];

          // DEF-E3-86: an approved add-user request waiting for this person decides the role
          // and is completed by this account creation.
          let pendingRequest: PendingAddUserRequest | null = null;
          let membershipRole: MembershipRoleRow | null = null;
          if (user_type === 'primary') {
            membershipRole = membershipRoles.find((r) => r.key === 'PRIMARY_REPRESENTATIVE') ?? null;
            if (!membershipRole) throw new Error('Entity membership role PRIMARY_REPRESENTATIVE not configured');
          } else {
            const { data: pendingRows, error: pendingError } = await supabaseAdmin
              .from('entity_user_access_requests')
              .select('id, reference, subject_email, requested_role_id, submitted_by, decided_by, decided_at')
              .eq('entity_id', licensee_id)
              .eq('request_type', 'ADD_USER')
              .eq('status', 'APPROVED_PENDING_PROVISIONING');
            if (pendingError) throw pendingError;
            pendingRequest = matchPendingAddUserRequest(pendingRows as PendingAddUserRequest[], email);
            const chosen = roleForNewSecondaryUser(pendingRequest, membershipRoles);
            if (!chosen.role) throw new Error(chosen.refusal ?? 'Entity membership role not configured');
            membershipRole = chosen.role;
          }

          const { data: membershipRow, error: membershipError } = await supabaseAdmin
            .from('entity_user_memberships')
            .insert({
              user_id: userData.user.id,
              entity_id: licensee_id,
              membership_role_id: membershipRole.id,
              status: 'APPROVED',
              requested_at: nowIso,
              verified_at: nowIso,
              approved_at: nowIso,
              effective_from: nowIso,
              requested_by: pendingRequest?.submitted_by ?? null,
              approved_by: pendingRequest?.decided_by ?? null,
              authority_evidence_reference: pendingRequest ? pendingRequest.reference : 'Admin-provisioned entity web user',
            })
            .select('id')
            .single();
          if (membershipError) throw membershipError;

          if (pendingRequest) {
            const { error: completeError } = await supabaseAdmin.rpc('entity_access_request_complete_provisioning', {
              _request_id: pendingRequest.id,
              _membership_id: (membershipRow as { id: string }).id,
              _actor: callerId,
            });
            if (completeError) throw completeError;
            completedAccessRequest = { reference: pendingRequest.reference, role_label: membershipRole.label };
          }
        } catch (linkErr: any) {
          console.error('Failed to provision entity membership/access:', linkErr?.message || linkErr);
          // DEF-E4-26: never leave a half-created account. Remove what this request wrote.
          const newUserId = userData.user.id;
          await supabaseAdmin.from('entity_user_memberships').delete().eq('user_id', newUserId);
          await supabaseAdmin.from('entity_user_access').delete().eq('user_id', newUserId);
          const { error: removeErr } = await supabaseAdmin.auth.admin.deleteUser(newUserId);
          const duplicatePrimary = user_type === 'primary' && String(linkErr?.code) === '23505';
          const body = removeErr
            ? {
                error: `Entity access could not be provisioned and the new account could not be removed (${removeErr.message}). Please contact support.`,
                code: 'ACCOUNT_CLEANUP_FAILED',
              }
            : duplicatePrimary
              ? { error: PRIMARY_USER_EXISTS_MESSAGE, code: 'PRIMARY_USER_EXISTS' }
              : {
                  error: `Entity access could not be provisioned: ${linkErr?.message || 'unknown error'}. No account was created.`,
                  code: 'ENTITY_ACCESS_NOT_PROVISIONED',
                };
          return new Response(JSON.stringify(body), {
            status: 200,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
      }


      // Belt-and-braces: for internal employees, strip any auto-seeded
      // Applicant dynamic role that legacy triggers may have added, so the
      // final dynamic-role set contains only the admin's selection.
      if (user_type === 'employee') {
        try {
          const { data: applicantRoleRow } = await supabaseAdmin
            .from('roles')
            .select('id')
            .eq('name', 'Applicant')
            .maybeSingle();
          const applicantRoleId = (applicantRoleRow as any)?.id;
          if (applicantRoleId && !dynamicRoleIds.includes(applicantRoleId)) {
            await supabaseAdmin
              .from('sec_user_roles')
              .delete()
              .eq('user_id', userData.user.id)
              .eq('role_id', applicantRoleId);
            await supabaseAdmin
              .from('user_dynamic_roles')
              .delete()
              .eq('user_id', userData.user.id)
              .eq('role_id', applicantRoleId);
          }
        } catch (cleanupErr) {
          console.error('Failed to strip auto-seeded Applicant dynamic role:', cleanupErr);
        }
      }

      // Persist role assignments. `sec_user_roles` is the canonical store;
      // `user_dynamic_roles` is kept as a compatibility mirror.
      if (dynamicRoleIds.length > 0) {
        const rows = dynamicRoleIds.map((rid) => ({ user_id: userData.user!.id, role_id: rid }));
        const { error: securError } = await supabaseAdmin
          .from("sec_user_roles")
          .upsert(
            rows.map((r) => ({ ...r, status: "active" })),
            { onConflict: "user_id,role_id" },
          );
        if (securError) {
          console.error("Failed to insert sec_user_roles:", securError.message);
        }
        const mirrorRows = rows.filter((r) => legacyRoleIds.has(r.role_id));
        const { error: udrError } = mirrorRows.length
          ? await supabaseAdmin.from("user_dynamic_roles").upsert(mirrorRows, { onConflict: "user_id,role_id" })
          : { error: null };
        if (udrError) {
          console.error("Failed to mirror user_dynamic_roles:", udrError.message);
        }
      }


      // Reconcile user_roles to match the actual selection.
      // The on_auth_user_created trigger auto-inserts an 'applicant' row
      // (safe default for self-signup). For admin-created accounts we must
      // replace it with the correct system_role(s) derived from the
      // selected dynamic roles, otherwise the user ends up with both the
      // chosen role AND 'applicant'.
      try {
        let systemRoles: string[] = [];
        if (dynamicRoleIds.length > 0) {
          const { data: roleRows } = await supabaseAdmin
            .from("roles")
            .select("system_role")
            .in("id", dynamicRoleIds);
          systemRoles = ((roleRows as any[]) || [])
            .map((r) => (r?.system_role && String(r.system_role).trim()) || effectiveRole)
            .filter((v: any) => typeof v === 'string' && v.length > 0);
          // Roles held only in the current role list have no older label: keep the safe baseline.
          if (systemRoles.length === 0 && effectiveRole) systemRoles = [effectiveRole];
        } else if (effectiveRole) {
          systemRoles = [effectiveRole];
        }
        // De-duplicate
        const uniqueRoles = Array.from(new Set(systemRoles));

        await supabaseAdmin.from("user_roles").delete().eq("user_id", userData.user.id);
        if (uniqueRoles.length > 0) {
          const urRows = uniqueRoles.map((r) => ({ user_id: userData.user!.id, role: r as any }));
          const { error: urError } = await supabaseAdmin.from("user_roles").insert(urRows);
          if (urError) {
            console.error("Failed to insert user_roles:", urError.message);
          }
        }
      } catch (rolesErr) {
        console.error("Failed to reconcile user_roles:", rolesErr);
      }

      // Everyone gets a set-up link, because nobody knows a working password. No credential is emailed.
      setupEmail = await requestSetupEmail(!staffPassword, async () => {
          const content = await accountSetupEmail(supabaseAdmin, {
            fullName: full_name,
            username: username || email,
            email,
            organisation: entity_name || null,
            link: await passwordSetupLink(supabaseAdmin, email),
          });
          return await supabaseAdmin.functions.invoke("send-notification", {
            body: {
              type: "email",
              to: email,
              actor_user_id: (__authzGate as any).userId ?? null,
              subject: ACCOUNT_SETUP_SUBJECT,
              // No password is ever emailed: the person sets their own through a one-time link.
              body: content.text,
              html: content.html,
            },
          });
      });
      if (setupEmail.status === 'not_sent') console.warn('Account setup email not sent:', setupEmail.code);
      if (setupEmail.status !== 'not_requested') {
        await logComplianceAudit(supabaseAdmin, {
          actorId: callerId, actionType: 'NOTIFICATION_SENT', objectType: 'account_setup_email', objectId: userData.user.id,
          afterValue: { outcome: setupEmail.status }, metadata: { function: 'create-web-user', reason: 'account_created' },
        });
      }

      // Fire template-driven notifications for entity user creation only.
      // Internal employees are not entity users and must not receive the
      // licensee "Portal access granted" notice. Best-effort.
      if (user_type === "primary" || user_type === "secondary") try {
        const event_key =
          user_type === "secondary" ? "entity.secondary_user_created" : "entity.primary_user_created";
        await supabaseAdmin.functions.invoke("dispatch-notification-event", {
          body: {
            event_key,
            entity_type: "user",
            entity_id: userData.user.id,
            payload: {
              new_user_id: userData.user.id,
              full_name,
              email,
              entity_name: entity_name || "",
              licensee_id: licensee_id || null,
              user_type: user_type || "primary",
            },
          },
        });
      } catch (dispatchErr) {
        console.warn("dispatch entity user creation failed:", dispatchErr);
      }
    }

    return new Response(JSON.stringify({ user: userData.user, setup_email: setupEmail, access_request: completedAccessRequest }), {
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
