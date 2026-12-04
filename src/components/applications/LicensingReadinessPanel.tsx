import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { Alert, AlertDescription, AlertTitle } from '@/components/ui/alert';
import { Badge } from '@/components/ui/badge';
import { AlertTriangle, CheckCircle2, ShieldCheck } from 'lucide-react';
import {
  blockingReadinessGates,
  isReadinessGateClear,
  readinessGateLabel,
  readinessGateReason,
  type LicensingReadiness,
} from '@/lib/licensingReadiness';

interface Props {
  applicationId: string;
}

/**
 * Shows staff the same server check final approval uses, gate by gate, so the
 * page can never look clear while the server would refuse the decision.
 */
export function LicensingReadinessPanel({ applicationId }: Props) {
  const { data, isLoading, isError } = useQuery({
    queryKey: ['application-licensing-readiness', applicationId],
    enabled: !!applicationId,
    queryFn: async () => {
      const { data, error } = await supabase.rpc('application_licensing_readiness_view', {
        _application_id: applicationId,
      });
      if (error) throw error;
      return data as unknown as LicensingReadiness;
    },
  });

  if (isLoading) return null;

  if (isError || !data) {
    return (
      <Alert variant="destructive">
        <AlertTriangle className="h-4 w-4" />
        <AlertTitle>Licensing prerequisites could not be checked</AlertTitle>
        <AlertDescription>
          The prerequisite check is unavailable right now. Final approval will still be checked by the server.
        </AlertDescription>
      </Alert>
    );
  }

  const gates = Array.isArray(data.gates) ? data.gates : [];
  const blocking = blockingReadinessGates(data);
  const ready = data.state === 'PASS' && blocking.length === 0;

  return (
    <Alert variant={ready ? 'default' : 'destructive'} data-testid="licensing-readiness-panel">
      {ready ? <ShieldCheck className="h-4 w-4" /> : <AlertTriangle className="h-4 w-4" />}
      <AlertTitle>
        {ready
          ? 'Licensing prerequisites satisfied'
          : `Final approval blocked by ${blocking.length} prerequisite${blocking.length === 1 ? '' : 's'}`}
      </AlertTitle>
      <AlertDescription>
        <ul className="mt-2 space-y-1 text-sm">
          {gates.map((gate) => {
            const clear = isReadinessGateClear(gate);
            return (
              <li key={gate.gate} className="flex items-start gap-2">
                {clear ? (
                  <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-muted-foreground" />
                ) : (
                  <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
                )}
                <span className="font-medium">{readinessGateLabel(gate.gate)}</span>
                {clear ? (
                  <Badge variant="outline">{gate.state === 'NOT_APPLICABLE' ? 'Not applicable' : 'Clear'}</Badge>
                ) : (
                  <span>— {readinessGateReason(gate)}</span>
                )}
              </li>
            );
          })}
        </ul>
      </AlertDescription>
    </Alert>
  );
}
