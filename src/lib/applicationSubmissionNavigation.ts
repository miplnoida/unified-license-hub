import type { QueryClient } from '@tanstack/react-query';
import type { NavigateFunction } from 'react-router-dom';

/** Call only after server-confirmed submission. Leave the edit gate before refreshing it. */
export function returnToApplicationsAfterSubmission(navigate: NavigateFunction, queryClient: QueryClient) {
  navigate('/applications', { replace: true });
  // A refresh failure must never turn a successful submission into an apparent failure.
  void Promise.all([
    queryClient.invalidateQueries({ queryKey: ['applications'] }),
    queryClient.invalidateQueries({ queryKey: ['pre-licensee-applications'] }),
    queryClient.invalidateQueries({ queryKey: ['applicant-metrics'] }),
  ]).catch(() => console.warn('Application submitted; application-list refresh could not complete.'));
}