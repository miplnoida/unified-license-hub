import { supabase } from '@/integrations/supabase/client';

/**
 * Whether an institution has a current Primary User. The answer comes only from the
 * server routine `entity_primary_user_status`; screens never derive it from account
 * labels, and a failed read is an error - never "no Primary User".
 */
export type PrimaryUserStatus = 'present' | 'missing';

export const PRIMARY_USER_STATUS_KEY = 'entity-primary-user-status';

export const PRIMARY_USER_REQUIRED_TEXT =
  'This institution has no Primary User. It cannot use post-licence services, returns or information requests until one is created.';

export const PRIMARY_USER_STATUS_ERROR_TEXT =
  'The Primary User status could not be checked. You may not have access to this institution, or the service is unavailable.';

export const APPLICANT_PORTAL_USERS_NOTE =
  "Your institution's portal users are managed by the regulator. Post-licence services are used through those accounts, not this one.";

/** Staff link to the institution's Web Users tab. */
export function webUsersTabPath(entityId: string): string {
  return `/admin/licensees/${entityId}?tab=web-users`;
}

/** Reads the server answer; anything other than an explicit yes/no is an error. */
export function parsePrimaryUserStatus(data: unknown): PrimaryUserStatus {
  const hasPrimary = (data as { has_primary?: unknown } | null)?.has_primary;
  if (hasPrimary === true) return 'present';
  if (hasPrimary === false) return 'missing';
  throw new Error('Primary User status unavailable');
}

export async function loadPrimaryUserStatus(entityId: string): Promise<PrimaryUserStatus> {
  const { data, error } = await (supabase as any).rpc('entity_primary_user_status', { _entity_id: entityId });
  if (error) throw new Error(error.message || 'Primary User status unavailable');
  return parsePrimaryUserStatus(data);
}

/** Whether a screen may offer "Primary User" for an institution, and why not. */
export type PrimaryChoice =
  | { allowed: true }
  | { allowed: false; reason: 'no_institution' | 'checking' | 'unavailable' | 'exists'; message: string };

export const PRIMARY_USER_EXISTS_TEXT =
  'This institution already has a Primary User. Use the Primary User change process to replace them.';

/**
 * Only an explicit server "missing" allows the choice: still loading, a failed read or no
 * institution selected all refuse. `create-web-user` remains the authority.
 */
export function primaryUserChoice(
  entityId: string | null | undefined,
  status: PrimaryUserStatus | undefined,
  state: { isLoading: boolean; isError: boolean },
): PrimaryChoice {
  if (!entityId) return { allowed: false, reason: 'no_institution', message: 'Select the institution first.' };
  if (state.isError) return { allowed: false, reason: 'unavailable', message: PRIMARY_USER_STATUS_ERROR_TEXT };
  if (state.isLoading || status === undefined) {
    return { allowed: false, reason: 'checking', message: 'Checking whether this institution has a Primary User…' };
  }
  if (status === 'present') return { allowed: false, reason: 'exists', message: PRIMARY_USER_EXISTS_TEXT };
  return { allowed: true };
}

/**
 * What staff are told after "Generate licence": a warning only when the server answers an
 * explicit `primary_user_required: true`; the Web Users link only with a usable institution id.
 */
export function generatedLicenceWarning(
  result: unknown,
): { text: string; webUsersPath: string | null } | null {
  const r = (result ?? {}) as { primary_user_required?: unknown; licensee_id?: unknown };
  if (r.primary_user_required !== true) return null;
  const id = typeof r.licensee_id === 'string' && r.licensee_id.trim() ? r.licensee_id.trim() : null;
  return { text: PRIMARY_USER_REQUIRED_TEXT, webUsersPath: id ? webUsersTabPath(id) : null };
}
