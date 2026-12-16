/**
 * Profile → Notifications. Shares the single canonical preference matrix with
 * Settings → Notifications so both surfaces read and write the same model.
 */
import { NotificationPreferenceMatrix } from '@/components/notifications/NotificationPreferenceMatrix';
import { useNotificationPreferenceAccess } from '@/hooks/useNotificationPreferenceAccess';

export default function NotificationPreferences() {
  const canView = useNotificationPreferenceAccess();
  if (!canView) return null;
  return <NotificationPreferenceMatrix />;
}
