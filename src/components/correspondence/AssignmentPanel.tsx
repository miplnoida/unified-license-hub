import { useState } from 'react';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Loader2, UserCog } from 'lucide-react';
import { toast } from 'sonner';
import { UNITS } from '@/pages/correspondence/seed';
import { useAssignCorrespondence, useInternalOfficers } from '@/hooks/useCorrespondence';

function assignmentError(e: unknown): string {
  const text = String((e as { message?: string })?.message ?? '');
  if (text.includes('not_authorized')) return 'You do not have permission to assign this thread.';
  if (text.includes('officer_not_internal') || text.includes('officer_not_found')) return 'The selected officer is not an active staff account.';
  return 'The assignment could not be saved. Please try again.';
}

/**
 * Thread owner. The officer is a real staff account (its id is stored), because
 * response-deadline notices are sent to the assigned officer.
 */
export function AssignmentPanel({
  threadId,
  unit,
  officer,
  officerId,
  canAssign = true,
}: {
  threadId: string;
  unit: string | null;
  officer: string | null;
  officerId?: string | null;
  canAssign?: boolean;
}) {
  const [u, setU] = useState(unit ?? UNITS[0]);
  const [o, setO] = useState(officerId ?? 'unassigned');
  const assign = useAssignCorrespondence(threadId);
  const { data: officers = [] } = useInternalOfficers();

  const save = async () => {
    try {
      const picked = officers.find((x) => x.id === o);
      await assign.mutateAsync({
        thread_id: threadId,
        unit: u,
        officer: picked?.full_name ?? null,
        officer_id: o === 'unassigned' ? null : o,
      });
      toast.success('Assignment updated');
    } catch (e) {
      toast.error(assignmentError(e));
    }
  };

  return (
    <div className="space-y-3">
      <div className="flex items-center gap-2 text-sm">
        <UserCog className="h-4 w-4 text-muted-foreground" />
        <span className="text-muted-foreground">Currently assigned:</span>
        <span className="font-medium">{unit ?? 'Unassigned'}</span>
        <span className="text-muted-foreground">→</span>
        <span className="font-medium">{officer ?? 'No officer'}</span>
      </div>
      {officer && !officerId && (
        <p className="text-xs text-amber-700">
          This name is not linked to a staff account, so deadline notices cannot reach it. Choose an officer below.
        </p>
      )}
      {canAssign ? (
        <>
          <div className="grid grid-cols-2 gap-3">
            <div>
              <Label className="text-xs">Assign to unit</Label>
              <Select value={u} onValueChange={setU}>
                <SelectTrigger aria-label="Assign to unit"><SelectValue /></SelectTrigger>
                <SelectContent>
                  {UNITS.map((x) => <SelectItem key={x} value={x}>{x}</SelectItem>)}
                  {u && !UNITS.includes(u) && <SelectItem value={u}>{u}</SelectItem>}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label className="text-xs">Officer</Label>
              <Select value={o} onValueChange={setO}>
                <SelectTrigger aria-label="Officer"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="unassigned">No officer</SelectItem>
                  {officers.map((x) => <SelectItem key={x.id} value={x.id}>{x.full_name}</SelectItem>)}
                  {o !== 'unassigned' && !officers.some((x) => x.id === o) && officer && (
                    <SelectItem value={o}>{officer}</SelectItem>
                  )}
                </SelectContent>
              </Select>
            </div>
          </div>
          <div className="flex justify-end">
            <Button data-rbac="correspondence_management.dispatch" size="sm" onClick={save} disabled={assign.isPending}>
              {assign.isPending && <Loader2 className="h-3.5 w-3.5 mr-1 animate-spin" />}Save assignment
            </Button>
          </div>
        </>
      ) : (
        <p className="text-xs text-muted-foreground">You can view the assignment but not change it.</p>
      )}
    </div>
  );
}
