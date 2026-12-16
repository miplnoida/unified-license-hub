import { useMemo } from 'react';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import type { MasterNameState } from '@/lib/formAnswerDisplay';

const NO_NAMES: Record<string, string> = {};

/**
 * Names of the list records a form answer points at, looked up by id so a retired record
 * still shows its name and large lists (cities, states) are never fetched whole.
 */
export function useMasterItemNames(ids: string[]): MasterNameState {
  const joined = ids.join('|');
  // eslint-disable-next-line react-hooks/exhaustive-deps
  const key = useMemo(() => Array.from(new Set(ids)).sort(), [joined]);
  const query = useQuery({
    queryKey: ['master_item_names', key],
    enabled: key.length > 0,
    staleTime: 5 * 60 * 1000,
    queryFn: async () => {
      const names: Record<string, string> = {};
      for (let start = 0; start < key.length; start += 100) {
        const { data, error } = await supabase
          .from('master_data_items' as never)
          .select('id,name')
          .in('id', key.slice(start, start + 100));
        if (error) throw error;
        for (const row of (data || []) as unknown as Array<{ id: string; name: string }>) names[String(row.id)] = row.name;
      }
      return names;
    },
  });
  const names = query.data ?? NO_NAMES;
  const loading = key.length > 0 && query.isLoading;
  const failed = query.isError;
  return useMemo(() => ({ names, loading, failed }), [names, loading, failed]);
}
