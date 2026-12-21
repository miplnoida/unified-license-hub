// DEF-E3-86 (owner decision 2026-12-21): when staff create the account for a person named in an
// approved add-user request, the request decides the institution role and is completed.

export interface PendingAddUserRequest {
  id: string;
  reference: string;
  subject_email: string | null;
  requested_role_id: string | null;
  submitted_by: string | null;
  decided_by: string | null;
  decided_at: string | null;
}

export interface MembershipRoleRow {
  id: string;
  key: string;
  label: string;
  is_active: boolean;
  is_primary_representative: boolean;
}

/** The approved request waiting for this email address, newest decision first; null when none. */
export function matchPendingAddUserRequest(
  requests: PendingAddUserRequest[] | null | undefined,
  email: string,
): PendingAddUserRequest | null {
  const wanted = String(email ?? "").trim().toLowerCase();
  if (!wanted) return null;
  const matches = (requests ?? [])
    .filter((r) => String(r.subject_email ?? "").trim().toLowerCase() === wanted)
    .sort((a, b) => String(b.decided_at ?? "").localeCompare(String(a.decided_at ?? "")));
  return matches[0] ?? null;
}

/**
 * The role the new Secondary User receives. With an approved request it is the requested role,
 * and a role that is missing, switched off or the Primary position refuses the creation rather
 * than silently granting a different role. Without a request the standing default applies.
 */
export function roleForNewSecondaryUser(
  request: PendingAddUserRequest | null,
  roles: MembershipRoleRow[],
  defaultRoleKey = "FILING_USER",
): { role: MembershipRoleRow | null; refusal: string | null } {
  if (!request) {
    const role = roles.find((r) => r.key === defaultRoleKey) ?? null;
    return { role, refusal: role ? null : `Entity membership role ${defaultRoleKey} not configured` };
  }
  const role = roles.find((r) => r.id === request.requested_role_id) ?? null;
  if (!role || !role.is_active || role.is_primary_representative) {
    return {
      role: null,
      refusal: `The role approved in request ${request.reference} is no longer available. Ask the institution to submit a new request.`,
    };
  }
  return { role, refusal: null };
}
