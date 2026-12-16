import { useUserDynamicPermissions } from '@/hooks/usePermissions';

/** Presentation gate only; notification delivery and server authority are unchanged. */
export function useNotificationPreferenceAccess(): boolean {
  const { isInternal, isLoading, hasPermission } = useUserDynamicPermissions();
  return !isLoading && isInternal && hasPermission('notification_management', 'view');
}