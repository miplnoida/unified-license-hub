import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireUserPermission } from "../_shared/authz.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req) => {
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

    const { email, password, full_name, user_type, entity_name, role, licensee_id, role_id, role_ids, gender, send_email, position, username, regulator_id } = await req.json();

    // Normalize role_ids: accept array (preferred) or single role_id (back-compat)
    const dynamicRoleIds: string[] = Array.isArray(role_ids) && role_ids.length > 0
      ? role_ids.filter((x: any) => typeof x === 'string' && x.length > 0)
      : (role_id ? [role_id] : []);
    const primaryRoleId: string | null = dynamicRoleIds[0] || null;

    if (!email || !password || !full_name) {
      return new Response(JSON.stringify({ error: "Missing required fields" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // S3 (DEF-E4-01): the caller must be allowed to grant every requested role.
    // Decided by the same database rule as the Edit roles command, before any
    // account is created.
    const callerId = (__authzGate as any).userId as string;
    // S3 v3: malformed role lists are refused before anything else happens.
    const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
    if (dynamicRoleIds.some((r) => typeof r !== "string" || !UUID_RE.test(r)) || new Set(dynamicRoleIds).size !== dynamicRoleIds.length) {
      return new Response(JSON.stringify({ error: "The selected roles are not valid", code: "INVALID_ROLE_LIST" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    // S3 v3: the create authority itself is re-checked here (operation-specific), not only by the gate.
    {
      const { data: mayCreate, error: createAuthErr } = await supabaseAdmin.rpc("has_permission", { _user_id: callerId, _module: "user_management", _action: "create" });
      if (createAuthErr || mayCreate !== true) {
        return new Response(JSON.stringify({ error: "You are not allowed to create accounts", code: "CREATE_NOT_ALLOWED" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }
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
    // An institution account may be created only for an institution inside the caller's regulator scope.
    if (licensee_id && callerIsSuper !== true) {
      const { data: lic } = await supabaseAdmin.from("licensees").select("id").eq("id", licensee_id).maybeSingle();
      // v3: scope comes from the institution's regulators (sector, supervision assignment, reporting
      // obligations), never from the lead officer field.
      const { data: covered, error: covErr } = await supabaseAdmin.rpc("sec_actor_covers_entity", { _actor: callerId, _entity_id: licensee_id });
      if (!lic || covErr || covered !== true) {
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

    // S3 (DEF-E4-01): the built-in sign-in level can never exceed what the caller may grant.
    // Covers a caller-supplied `role` and the older role list's mapping
    // (System Administrator -> super_admin).
    if (callerIsSuper !== true && ["admin", "super_admin", "developer"].includes(String(effectiveRole))) {
      return new Response(JSON.stringify({ error: "Only a Super Administrator can create an account at this level", code: "LEVEL_NOT_GRANTABLE" }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Create the auth user with metadata
    const { data: userData, error: createError } = await supabaseAdmin.auth.admin.createUser({
      email,
      password,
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

    // Update profile with additional fields
    if (userData.user) {
      const isEntityWebUser = (user_type === 'primary' || user_type === 'secondary') && !!licensee_id;

      const updates: Record<string, any> = { force_password_change: true };
      if (primaryRoleId) updates.role_id = primaryRoleId;
      if (gender) updates.gender = gender;
      if (licensee_id) updates.licensee_id = licensee_id;
      if (user_type === 'employee' && regulator_id) updates.regulator_id = regulator_id;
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
        console.error("Failed to update profile:", updateError.message);
      }

      // Provision the entity link. Returns/portal server-side rules read
      // `entity_user_memberships` (capabilities) and `entity_user_access`
      // (read access) — without these rows the user can sign in but cannot
      // see or file anything for the entity.
      if (isEntityWebUser) {
        try {
          const membershipRoleKey = user_type === 'primary' ? 'PRIMARY_REPRESENTATIVE' : 'FILING_USER';
          const { data: membershipRole } = await supabaseAdmin
            .from('entity_membership_roles')
            .select('id')
            .eq('key', membershipRoleKey)
            .maybeSingle();

          const nowIso = new Date().toISOString();

          if ((membershipRole as any)?.id) {
            const { error: membershipError } = await supabaseAdmin
              .from('entity_user_memberships')
              .insert({
                user_id: userData.user.id,
                entity_id: licensee_id,
                membership_role_id: (membershipRole as any).id,
                status: 'APPROVED',
                requested_at: nowIso,
                verified_at: nowIso,
                approved_at: nowIso,
                effective_from: nowIso,
                authority_evidence_reference: 'Admin-provisioned entity web user',
              });
            if (membershipError) throw membershipError;
          } else {
            throw new Error(`Entity membership role ${membershipRoleKey} not configured`);
          }

          const { error: accessError } = await supabaseAdmin
            .from('entity_user_access')
            .insert({
              user_id: userData.user.id,
              entity_id: licensee_id,
              access_type: user_type === 'primary' ? 'primary_user' : 'secondary_contact',
              is_active: true,
            });
          if (accessError) throw accessError;
        } catch (linkErr: any) {
          console.error('Failed to provision entity membership/access:', linkErr?.message || linkErr);
          return new Response(JSON.stringify({
            error: `Account created but entity access could not be provisioned: ${linkErr?.message || 'unknown error'}. Please contact support.`,
            user: userData.user,
          }), {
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
        const { error: udrError } = await supabaseAdmin
          .from("user_dynamic_roles")
          .upsert(rows, { onConflict: "user_id,role_id" });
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

      // Send credentials email
      if (send_email) {
        try {
          await supabaseAdmin.functions.invoke("send-notification", {
            body: {
              type: "email",
              to: email,
              actor_user_id: (__authzGate as any).userId ?? null,
              subject: "Your Account Credentials",
              body: `Dear ${full_name},\n\nYour account has been created for ${entity_name || 'the platform'}.\n\nUsername: ${username || email}\nEmail: ${email}\nTemporary Password: ${password}\n\nPlease log in and change your password immediately after first login.\n\nRegards,\nAdministration Team`,
            },
          });
        } catch (emailErr) {
          console.error("Failed to send credentials email:", emailErr);
        }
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

    return new Response(JSON.stringify({ user: userData.user }), {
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
