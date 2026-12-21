/**
 * Row action on the AML/CFT institutions list: shows the recorded applicability of
 * AML/CFT supervision and lets an authorised officer record it. Whether the caller
 * may record it is answered by the server (`can_manage_perimeter`); the command re-checks.
 */
import { useState } from 'react';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { useAssessmentCreationEligibility } from '@/hooks/useSupervisoryAssessmentProgrammes';
import { AmlPerimeterRecord } from '@/components/supervision/aml/AmlPerimeterRecord';

const STATE_TEXT: Record<string, string> = {
  PERIMETER_ESTABLISHED: 'AML/CFT supervision is recorded as applicable to this institution.',
  DOMAIN_NOT_APPLICABLE: 'AML/CFT supervision is recorded as not applicable to this institution.',
  PERIMETER_NOT_ESTABLISHED: 'No AML/CFT applicability has been recorded for this institution yet.',
};

export function AmlApplicabilityDialog({ entityId, entityName }: { entityId: string; entityName: string }) {
  const [open, setOpen] = useState(false);
  const eligibility = useAssessmentCreationEligibility(open ? entityId : null, 'AML_CFT');
  const state = eligibility.data?.state ?? '';
  return (
    <>
      <Button size="sm" variant="ghost" onClick={() => setOpen(true)}>Applicability</Button>
      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent className="sm:max-w-lg">
          <DialogHeader>
            <DialogTitle>AML/CFT applicability: {entityName}</DialogTitle>
            <DialogDescription>An assessment can be started only after applicability has been recorded with its basis.</DialogDescription>
          </DialogHeader>
          {eligibility.isLoading && <p className="text-sm text-muted-foreground">Checking the recorded applicability…</p>}
          {eligibility.isError && <p className="text-sm text-destructive">The applicability record is not available to you for this institution.</p>}
          {eligibility.data && (
            <div className="space-y-3">
              <p className="text-sm" data-testid="aml-applicability-state">{STATE_TEXT[state] ?? eligibility.data.reason ?? 'Applicability has not been recorded.'}</p>
              {eligibility.data.determined_at && <p className="text-xs text-muted-foreground">Recorded {String(eligibility.data.determined_at).slice(0, 10)}</p>}
              {eligibility.data.can_manage_perimeter
                ? <AmlPerimeterRecord entityId={entityId} />
                : <p className="text-xs text-muted-foreground">Only an officer with AML/CFT approval or configuration authority can record applicability.</p>}
            </div>
          )}
        </DialogContent>
      </Dialog>
    </>
  );
}
