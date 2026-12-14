import type { ReactNode } from 'react';
import { AlertTriangle, RefreshCw } from 'lucide-react';
import { Alert, AlertDescription, AlertTitle } from '@/components/ui/alert';
import { Button } from '@/components/ui/button';
import { usePrimaryUserStatus } from '@/hooks/usePrimaryUserStatus';
import { PRIMARY_USER_REQUIRED_TEXT, PRIMARY_USER_STATUS_ERROR_TEXT } from '@/lib/institutionPrimaryUser';

interface Props {
  entityId: string | null | undefined;
  /** The next step offered with the notice: the create button, or a link to Web Users. */
  action?: ReactNode;
}

/**
 * Staff notice that an institution has no Primary User. Three states only: missing
 * (notice), present (nothing), read failed (an error with Retry - never the notice).
 */
export default function PrimaryUserRequiredNotice({ entityId, action }: Props) {
  const { data, isLoading, isError, refetch, isFetching } = usePrimaryUserStatus(entityId);

  if (!entityId || isLoading) return null;

  if (isError) {
    return (
      <Alert variant="destructive" data-testid="primary-user-status-error">
        <AlertTriangle className="h-4 w-4" />
        <AlertTitle>Primary User status unavailable</AlertTitle>
        <AlertDescription className="flex flex-wrap items-center justify-between gap-3">
          <span>{PRIMARY_USER_STATUS_ERROR_TEXT}</span>
          <Button variant="outline" size="sm" onClick={() => refetch()} disabled={isFetching}>
            <RefreshCw className="h-4 w-4 mr-1" />Retry
          </Button>
        </AlertDescription>
      </Alert>
    );
  }

  if (data !== 'missing') return null;

  return (
    <Alert className="border-warning/40 bg-warning/5" data-testid="primary-user-required-notice">
      <AlertTriangle className="h-4 w-4 text-warning" />
      <AlertTitle>Primary User required</AlertTitle>
      <AlertDescription className="flex flex-wrap items-center justify-between gap-3">
        <span>{PRIMARY_USER_REQUIRED_TEXT}</span>
        {action}
      </AlertDescription>
    </Alert>
  );
}
