// Recipient rule `regulator_permission_holders` ({ module, action }).
//
// Who is told: internal staff attached to the record's regulator who hold the named
// permission (server routine `notification_regulator_permission_holders`). When nobody
// does, the routine answers that regulator's administrators instead - accounts holding the
// `admin` role whose own regulator is that regulator - and the fallback is recorded.
// Global rights alone (a break-glass account not attached to the regulator) never qualify.
// The regulator always comes from the stored record, never from the request.

export const PERMISSION_HOLDER_BASIS = "permission_holder";
export const REGULATOR_ADMIN_FALLBACK_BASIS = "regulator_admin_fallback";
export const FALLBACK_LOG_REASON = "permission_holders_empty_fallback_regulator_admins";

export interface HolderRow {
  user_id?: string | null;
  basis?: string | null;
}

export interface HolderResolution {
  recipients: string[];
  /** True when no permission holder exists and the regulator's administrators were used. */
  fallbackUsed: boolean;
}

export function resolveHolderRows(rows: HolderRow[] | null | undefined): HolderResolution {
  const holders = new Set<string>();
  const admins = new Set<string>();
  for (const row of rows ?? []) {
    const id = typeof row?.user_id === "string" ? row.user_id.trim() : "";
    if (!id) continue;
    if (row.basis === PERMISSION_HOLDER_BASIS) holders.add(id);
    else if (row.basis === REGULATOR_ADMIN_FALLBACK_BASIS) admins.add(id);
  }
  // Administrators are used only when there is no permission holder at all.
  if (holders.size > 0) return { recipients: [...holders], fallbackUsed: false };
  return { recipients: [...admins], fallbackUsed: true };
}

/** Which stored record names the regulator for each entity type the rule supports. */
export function regulatorSourceFor(entityType: string | null | undefined): "license" | "licensee" | null {
  const t = String(entityType || "").toLowerCase();
  if (t === "license") return "license";
  if (t === "licensee" || t === "licensee_web_users") return "licensee";
  return null;
}

/** Only well-formed `module`/`action` names reach the server routine. */
export function ruleModuleAction(rule: { module?: unknown; action?: unknown }): { module: string; action: string } | null {
  const ok = (v: unknown): v is string => typeof v === "string" && /^[a-z][a-z0-9_]{1,63}$/.test(v);
  return ok(rule.module) && ok(rule.action) ? { module: rule.module, action: rule.action } : null;
}
