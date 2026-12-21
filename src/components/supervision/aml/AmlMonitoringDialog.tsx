/**
 * Row action on the AML/CFT institutions list: opens the governed risk monitoring
 * record (review schedule, events, reassessment and schedule decisions) so AML/CFT
 * staff reach it from their own workspace. The server decides what the caller may
 * see and do; this only hosts the existing panel.
 */
import { useState } from 'react';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { AmlRiskMonitoringPanel } from '@/components/supervision/aml/AmlRiskMonitoringPanel';

export function AmlMonitoringDialog({ entityId, entityName }: { entityId: string; entityName: string }) {
  const [open, setOpen] = useState(false);
  return (
    <>
      <Button size="sm" variant="ghost" onClick={() => setOpen(true)}>Monitoring</Button>
      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-4xl">
          <DialogHeader>
            <DialogTitle>Risk monitoring: {entityName}</DialogTitle>
            <DialogDescription>Review schedule, events awaiting consideration and recorded monitoring decisions.</DialogDescription>
          </DialogHeader>
          {open ? <AmlRiskMonitoringPanel entityId={entityId} /> : null}
        </DialogContent>
      </Dialog>
    </>
  );
}
