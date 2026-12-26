import { useState } from 'react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { Loader2, UserRoundCog } from 'lucide-react';
import { toast } from 'sonner';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { useEmployeeApprovers } from '@/hooks/useEmployeeApprovers';
import { applicationTriageUpdate } from '@/lib/applicationGovernedOps';

/** Assignment changes the handling officer only; the governed command retains authority. */
export function ApplicationOfficerAssignment({ applicationId, ownerId, audience }: {
  applicationId: string; ownerId?: string | null; audience: 'internal' | 'external';
}) {
  const [open, setOpen] = useState(false);
  if (audience !== 'internal') return null;
  return (
    <PermissionGate module="application_management" action="edit">
      <Button size="sm" variant="outline" data-rbac="application_management.edit" onClick={() => setOpen(true)}>
        <UserRoundCog className="mr-2 h-4 w-4" />{ownerId ? 'Change reviewing officer' : 'Assign reviewing officer'}
      </Button>
      {open && <OfficerDialog applicationId={applicationId} ownerId={ownerId} onClose={() => setOpen(false)} />}
    </PermissionGate>
  );
}

function OfficerDialog({ applicationId, ownerId, onClose }: {
  applicationId: string; ownerId?: string | null; onClose: () => void;
}) {
  const [selected, setSelected] = useState(ownerId || 'none');
  const officers = useEmployeeApprovers();
  const qc = useQueryClient();
  const mutation = useMutation({
    mutationFn: async () => {
      const result = await applicationTriageUpdate({ applicationIds: [applicationId], assignedTo: selected });
      if (!result.success || result.updated !== 1) throw new Error('The request was not assigned. Refresh it and try again.');
    },
    onSuccess: async () => {
      await Promise.all([
        ['application-case'], ['application-work-queue'], ['application-work-queue-counts'], ['supervisory-work-queue'],
      ].map(queryKey => qc.invalidateQueries({ queryKey })));
      toast.success('Reviewing officer updated');
      onClose();
    },
    onError: (error: Error) => toast.error(error.message || 'The reviewing officer could not be changed.'),
  });
  const options = (officers.data ?? []).filter(o => !o.status || o.status === 'active');
  return (
    <Dialog open onOpenChange={value => { if (!value && !mutation.isPending) onClose(); }}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>{ownerId ? 'Change reviewing officer' : 'Assign reviewing officer'}</DialogTitle>
          <DialogDescription>
            Choose the staff officer handling this request. This does not change the applicant, company, or approval steps.
          </DialogDescription>
        </DialogHeader>
        <div className="space-y-2">
          <Label htmlFor="application-reviewing-officer">Reviewing officer <span className="text-destructive">*</span></Label>
          <Select value={selected} onValueChange={setSelected} disabled={officers.isPending || officers.isError || mutation.isPending}>
            <SelectTrigger id="application-reviewing-officer" aria-label="Reviewing officer"><SelectValue placeholder="Choose a staff officer" /></SelectTrigger>
            <SelectContent>
              <SelectItem value="none">Choose a staff officer</SelectItem>
              {options.map(o => <SelectItem key={o.id} value={o.id}>{o.full_name || o.email || 'Staff officer'}</SelectItem>)}
            </SelectContent>
          </Select>
          {officers.isPending && <p className="text-sm text-muted-foreground">Loading staff officers…</p>}
          {officers.isError && <p role="alert" className="text-sm text-destructive">Staff officers could not be loaded. Close this window and try again.</p>}
          {!officers.isPending && !officers.isError && !options.length && <p className="text-sm text-muted-foreground">No staff officers are available to your account.</p>}
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={onClose} disabled={mutation.isPending}>Cancel</Button>
          <Button data-rbac="application_management.edit" onClick={() => mutation.mutate()} disabled={mutation.isPending || officers.isPending || officers.isError || !options.some(o => o.id === selected) || selected === ownerId}>
            {mutation.isPending && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}Save assignment
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}