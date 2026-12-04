import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { Badge } from '@/components/ui/badge';
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from '@/components/ui/collapsible';
import { AlertTriangle, CheckCircle2, ChevronDown, MinusCircle, ShieldCheck } from 'lucide-react';
import { cn } from '@/lib/utils';
import { FormRequirementList } from '@/components/applications/FormRequirementList';
import {
  blockingReadinessGates,
  isReadinessGateClear,
  readinessGateLabel,
  readinessGateReason,
  type LicensingReadiness,
  type ReadinessGate,
} from '@/lib/licensingReadiness';

interface Props {
  applicationId: string;
  /** Templates the page's forms view can open. */
  linkableTemplateIds?: string[];
  canManageForms?: boolean;
}

function blockerText(blocker: unknown): string | null {
  if (typeof blocker === 'string') return blocker;
  if (blocker && typeof blocker === 'object') {
    const b = blocker as Record<string, unknown>;
    const text = b.message ?? b.reason ?? b.description ?? b.label ?? b.gate;
    return typeof text === 'string' ? text : null;
  }
  return null;
}

function GateDetails({ gate, applicationId, linkableTemplateIds, canManageForms }: { gate: ReadinessGate } & Props) {
  const requirements = Array.isArray(gate.requirements) ? gate.requirements : [];
  const blockers = (Array.isArray(gate.blockers) ? gate.blockers : []).map(blockerText).filter(Boolean) as string[];
  return (
    <div className="space-y-3">
      <p>{readinessGateReason(gate)}</p>
      {requirements.length > 0 && (
        <FormRequirementList
          applicationId={applicationId}
          requirements={requirements}
          linkableTemplateIds={linkableTemplateIds}
          canManageForms={canManageForms}
          formLinkLabel="Open form"
        />
      )}
      {blockers.length > 0 && (
        <ul className="list-disc space-y-0.5 pl-5">
          {blockers.map((b, i) => <li key={`${i}-${b}`}>{b}</li>)}
        </ul>
      )}
    </div>
  );
}

/**
 * Shows staff the same server check final approval uses, gate by gate, with the
 * server's own reason for anything that blocks. A failed read is never shown as clear.
 */
export function LicensingReadinessPanel({ applicationId, linkableTemplateIds, canManageForms }: Props) {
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
      <section className="rounded-lg border border-destructive/50 bg-destructive/5 p-4 text-sm" role="alert">
        <div className="flex items-center gap-2 font-medium text-destructive">
          <AlertTriangle className="h-4 w-4" /> Licensing prerequisites could not be checked
        </div>
        <p className="mt-1 text-foreground">
          The prerequisite check is unavailable right now. Final approval will still be checked by the server.
        </p>
      </section>
    );
  }

  const gates = Array.isArray(data.gates) ? data.gates : [];
  const blocking = blockingReadinessGates(data);
  const ready = data.state === 'PASS' && blocking.length === 0;

  return (
    <section
      className={cn(
        'rounded-lg border bg-card p-4 text-sm',
        ready ? 'border-success/40' : 'border-destructive/40',
      )}
      data-testid="licensing-readiness-panel"
    >
      <div className={cn('flex items-center gap-2 font-display font-semibold', ready ? 'text-success' : 'text-destructive')}>
        {ready ? <ShieldCheck className="h-4 w-4" /> : <AlertTriangle className="h-4 w-4" />}
        {ready
          ? 'Licensing prerequisites satisfied'
          : `Final approval blocked by ${blocking.length} prerequisite${blocking.length === 1 ? '' : 's'}`}
      </div>

      <ul className="mt-3 space-y-1.5">
        {gates.map((gate) => {
          const clear = isReadinessGateClear(gate);
          const notApplicable = gate.state === 'NOT_APPLICABLE';
          const requirements = Array.isArray(gate.requirements) ? gate.requirements : [];

          if (clear) {
            const row = (
              <div className="flex flex-1 flex-wrap items-center gap-2 text-left">
                {notApplicable
                  ? <MinusCircle className="h-4 w-4 shrink-0 text-muted-foreground" />
                  : <CheckCircle2 className="h-4 w-4 shrink-0 text-success" />}
                <span className="font-medium text-foreground">{readinessGateLabel(gate.gate)}</span>
                <Badge
                  variant="outline"
                  className={cn('text-[11px]', notApplicable ? 'text-muted-foreground' : 'border-success/40 text-success')}
                >
                  {notApplicable ? 'Not applicable' : 'Clear'}
                </Badge>
              </div>
            );
            if (requirements.length === 0) {
              return <li key={gate.gate} className="flex items-center px-2 py-1">{row}</li>;
            }
            return (
              <li key={gate.gate}>
                <Collapsible>
                  <CollapsibleTrigger className="group flex w-full items-center justify-between gap-2 rounded-md px-2 py-1 hover:bg-muted/50">
                    {row}
                    <ChevronDown className="h-4 w-4 shrink-0 text-muted-foreground transition-transform group-data-[state=open]:rotate-180" />
                  </CollapsibleTrigger>
                  <CollapsibleContent className="px-2 pb-2 pt-2">
                    <FormRequirementList
                      applicationId={applicationId}
                      requirements={requirements}
                      linkableTemplateIds={linkableTemplateIds}
                      canManageForms={canManageForms}
                    />
                  </CollapsibleContent>
                </Collapsible>
              </li>
            );
          }

          return (
            <li key={gate.gate} className="rounded-md border border-destructive/30 bg-destructive/5">
              <Collapsible defaultOpen>
                <CollapsibleTrigger className="group flex w-full items-center justify-between gap-2 px-3 py-2">
                  <div className="flex flex-wrap items-center gap-2 text-left">
                    <AlertTriangle className="h-4 w-4 shrink-0 text-destructive" />
                    <span className="font-medium text-foreground">{readinessGateLabel(gate.gate)}</span>
                    <Badge variant="outline" className="border-destructive/50 text-[11px] text-destructive">
                      {gate.state === 'BUSINESS_CONFIGURATION_REQUIRED' ? 'Configuration required' : 'Blocking'}
                    </Badge>
                  </div>
                  <ChevronDown className="h-4 w-4 shrink-0 text-muted-foreground transition-transform group-data-[state=open]:rotate-180" />
                </CollapsibleTrigger>
                <CollapsibleContent className="border-t border-destructive/20 px-3 py-3 text-foreground">
                  <GateDetails
                    gate={gate}
                    applicationId={applicationId}
                    linkableTemplateIds={linkableTemplateIds}
                    canManageForms={canManageForms}
                  />
                </CollapsibleContent>
              </Collapsible>
            </li>
          );
        })}
      </ul>
    </section>
  );
}
