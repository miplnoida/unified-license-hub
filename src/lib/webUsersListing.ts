import { supabase } from '@/integrations/supabase/client';

export interface EntityWebUsersResult {
  users: any[];
  /** Plain reason when the list could not be read; null when the read succeeded. */
  error: string | null;
}

/**
 * Reads one institution's portal accounts through the permission-checked
 * `list-web-users` service. A refused or failed read is reported as an error,
 * never as an empty list, so the screen cannot mistake it for "no users".
 */
export async function loadEntityWebUsers(entityId: string): Promise<EntityWebUsersResult> {
  try {
    const { data, error } = await supabase.functions.invoke('list-web-users', {
      body: { licensee_id: entityId },
    });
    const refused = (data as { error?: string } | null)?.error;
    if (error || refused || !Array.isArray((data as any)?.profiles)) {
      return { users: [], error: 'You may not have permission to view them, or the service is unavailable.' };
    }
    // Defensive: never show an account that belongs to another institution.
    const users = ((data as any).profiles as any[])
      .filter(u => u?.licensee_id === entityId)
      .sort((a, b) => String(a.full_name || '').localeCompare(String(b.full_name || '')));
    return { users, error: null };
  } catch {
    return { users: [], error: 'You may not have permission to view them, or the service is unavailable.' };
  }
}

/**
 * Which account the screen may offer to create. Nothing is offered while either the
 * list or the Primary User status is unknown (loading or failed read). A Primary User is
 * offered only when the server routine `entity_primary_user_status` says the institution
 * has none - never from account labels. The server (`create-web-user`) remains the
 * authority and still refuses a second Primary User.
 */
export function webUserCreateOffer(
  primaryStatus: 'present' | 'missing' | null | undefined,
  loadError: string | null,
): 'primary' | 'secondary' | null {
  if (loadError) return null;
  if (primaryStatus === 'missing') return 'primary';
  if (primaryStatus === 'present') return 'secondary';
  return null;
}
