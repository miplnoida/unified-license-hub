import { supabase } from '@/integrations/supabase/client';

/**
 * The one place screens get a person's name for a record label. It asks the server routine
 * `profile_names`, which returns only id, name and email and decides who may see whom; screens
 * never read the accounts table for another person's details.
 */
export interface ProfileNameRow {
  id: string;
  full_name: string | null;
  email: string | null;
}

type LookupError = { message: string } | null;

export async function fetchProfileNames(
  ids: Iterable<string | null | undefined> | null | undefined,
): Promise<{ data: ProfileNameRow[]; error: LookupError }> {
  const unique = Array.from(new Set(Array.from(ids ?? []).filter((id): id is string => typeof id === 'string' && id.length > 0)));
  if (unique.length === 0) return { data: [], error: null };
  const rows: ProfileNameRow[] = [];
  for (let i = 0; i < unique.length; i += 500) {
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const { data, error } = await (supabase as any).rpc('profile_names', { _ids: unique.slice(i, i + 500) });
    if (error) return { data: [], error: { message: error.message } };
    rows.push(...((data ?? []) as ProfileNameRow[]));
  }
  return { data: rows, error: null };
}

export async function fetchProfileName(
  id: string | null | undefined,
): Promise<{ data: ProfileNameRow | null; error: LookupError }> {
  const { data, error } = await fetchProfileNames(id ? [id] : []);
  return { data: data[0] ?? null, error };
}
