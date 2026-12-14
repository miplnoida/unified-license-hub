import { useQuery } from '@tanstack/react-query';
import { fetchApplicationActionStates } from '@/lib/applicationActionPolicy';

/** Refresh on tab focus; commands still revalidate in their transaction. */
export function useApplicationActionStates(ids: string[], enabled = true) {
  const key = [...new Set(ids)].sort().join(',');
  return useQuery({
    queryKey: ['application-action-states', key],
    queryFn: () => fetchApplicationActionStates(key.split(',')),
    enabled: enabled && !!key,
    staleTime: 0,
  });
}