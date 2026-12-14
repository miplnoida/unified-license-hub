import { useQuery } from '@tanstack/react-query';
import { PRIMARY_USER_STATUS_KEY, loadPrimaryUserStatus } from '@/lib/institutionPrimaryUser';

/** Server answer to "does this institution have a current Primary User" (staff only). */
export function usePrimaryUserStatus(entityId: string | null | undefined, enabled = true) {
  return useQuery({
    queryKey: [PRIMARY_USER_STATUS_KEY, entityId],
    queryFn: () => loadPrimaryUserStatus(entityId as string),
    enabled: enabled && !!entityId,
    retry: false,
    staleTime: 0,
  });
}
