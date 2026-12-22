import { useRef, type ReactNode } from 'react';
import { Link, useParams, useSearchParams } from 'react-router-dom';
import { useEffectivePortalContext } from '@/hooks/useEffectivePortalContext';
import { useApplicationActionStates } from '@/hooks/useApplicationActionStates';
import { APPLICATION_LOCKED_MESSAGE } from '@/lib/applicationActionPolicy';
import { applicantCompletionLabel } from '@/lib/applicantApplicationActions';
import { Button } from '@/components/ui/button';

/** All applicant edit URLs share the same server decision; staff gates stay unchanged. */
export function ApplicationEditGate({ children }: { children: ReactNode }) {
  const params = useParams();
  const [search] = useSearchParams();
  const id = params.id || params.applicationId || search.get('draft');
  const portal = useEffectivePortalContext();
  const state = useApplicationActionStates(id ? [id] : [], !portal.loading && !portal.isInternal);
  // A draft created inside the open wizard gives the address its first application id. The wizard
  // stays mounted while that id is checked: unmounting it here used to throw away the step the
  // applicant had just moved to, so "Proceed to Forms" had to be pressed twice. The server
  // decision still applies as soon as it arrives, and every save is checked again by the server.
  const previousIdRef = useRef<string | null>(id ?? null);
  const createdHereRef = useRef<string | null>(null);
  if (previousIdRef.current !== (id ?? null)) {
    if (!previousIdRef.current && id) createdHereRef.current = id;
    previousIdRef.current = id ?? null;
  }
  if (!id || (!portal.loading && portal.isInternal)) return <>{children}</>;
  if ((portal.loading || state.isLoading) && createdHereRef.current === id) return <>{children}</>;
  if (portal.loading || state.isLoading) return <p role="status" className="p-6">Checking application permissions...</p>;
  if (state.data?.[id]?.can_edit === true) return <>{children}</>;
  return (
    <section className="rounded-lg border bg-card p-6 space-y-4" aria-label="Application editing restricted">
      <p role="alert">{state.isError ? 'Application permissions could not be checked. Please refresh and try again.' : APPLICATION_LOCKED_MESSAGE}</p>
      <div className="flex gap-3">
        <Button asChild variant="outline"><Link to={`/applications/${id}?view=readonly`}>View application</Link></Button>
        {state.data?.[id]?.can_complete && <Button asChild><Link to={`/applications/${id}?mode=complete&tab=fees`}>{applicantCompletionLabel(state.data?.[id])}</Link></Button>}
      </div>
    </section>
  );
}