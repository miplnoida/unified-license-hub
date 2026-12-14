// Pure rules for the "Primary User still missing" step of licence issue, shared by the
// function and its tests. Licence issue never creates or converts a portal user; it only
// decides whether staff must be told that the institution has no current Primary User.

export const PRIMARY_USER_REQUIRED_EVENT = "license.primary_user_required";
/** Routes the in-app notice to the institution's Web Users tab. */
export const PRIMARY_USER_REQUIRED_ENTITY_TYPE = "licensee_web_users";
export const PRIMARY_STATUS_UNAVAILABLE =
  "The Primary User status could not be read. The licence is issued; this step will be retried.";

export type PrimaryUserNoticeDecision =
  | { kind: "required" }
  | { kind: "not_required" }
  | { kind: "status_unknown" };

/**
 * `required` only when the server routine positively answers "no Primary User".
 * A failed or malformed read is `status_unknown`, never "no Primary User".
 */
export function primaryUserNoticeDecision(status: unknown, error: unknown): PrimaryUserNoticeDecision {
  if (error) return { kind: "status_unknown" };
  const hasPrimary = (status as { has_primary?: unknown } | null)?.has_primary;
  if (hasPrimary === true) return { kind: "not_required" };
  if (hasPrimary === false) return { kind: "required" };
  return { kind: "status_unknown" };
}

export interface PrimaryUserNoticeInput {
  licenseeId: string;
  licenseeName: string | null | undefined;
  licenseId: string;
  licenseNumber: string | null | undefined;
  baseUrl?: unknown;
}

/** Institution name, licence number and the link only: no person, password or setup link. */
export function primaryUserNoticePayload(input: PrimaryUserNoticeInput): Record<string, string> {
  const route = `/admin/licensees/${input.licenseeId}?tab=web-users`;
  const base = typeof input.baseUrl === "string" ? input.baseUrl.trim().replace(/\/+$/, "") : "";
  const payload: Record<string, string> = {
    entity_name: input.licenseeName || "The institution",
    license_number: input.licenseNumber || "",
    license_id: input.licenseId,
    licensee_id: input.licenseeId,
    route,
    cta_label: "Open Web Users",
  };
  if (/^https:\/\//i.test(base)) payload.cta_url = `${base}${route}`;
  return payload;
}
