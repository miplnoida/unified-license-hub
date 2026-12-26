import { useQuery } from '@tanstack/react-query';
import { Loader2 } from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import {
  AlertDialog, AlertDialogCancel, AlertDialogContent, AlertDialogDescription,
  AlertDialogFooter, AlertDialogHeader, AlertDialogTitle,
} from '@/components/ui/alert-dialog';
import { previewResponsibilityRemoval } from '@/hooks/useOperatingStructure';
import { errText } from './shared';

const KIND: Record<string, string> = {
  APPLICATION: 'Application', REGISTRATION: 'Registration', COMPLAINT: 'Complaint',
  COMPLAINT_INVESTIGATION_TASK: 'Complaint task', RETURN_REVIEW: 'Return review', PRUDENTIAL_ACTION: 'Supervisory action',
};
const kindLabel = (k: string) => KIND[k] || k.toLowerCase().replace(/_/g, ' ').replace(/^./, (c) => c.toUpperCase());

/**
 * Confirms ending a responsibility after showing the open work it affects. The server makes the same check
 * again when it saves; this only explains the outcome first.
 */
export function EndResponsibilityDialog({
  open, onOpenChange, person, place, target, onConfirm, busy,
}: {
  open: boolean;
  onOpenChange: (v: boolean) => void;
  person: string;
  place: string;
  target: { userId: string; sectorId?: string; portfolioId?: string } | null;
  onConfirm: () => void;
  busy?: boolean;
}) {
  const preview = useQuery({
    queryKey: ['responsibility-removal-preview', target],
    enabled: open && !!target,
    gcTime: 0,
    staleTime: 0,
    retry: false,
    queryFn: () => previewResponsibilityRemoval(target!),
  });
  const items = preview.data?.items ?? [];
  const blocked = !!preview.data?.blocked;

  return (
    <AlertDialog open={open} onOpenChange={onOpenChange}>
      <AlertDialogContent className="max-h-[85vh] overflow-y-auto">
        <AlertDialogHeader>
          <AlertDialogTitle>End {person}’s responsibility for {place}?</AlertDialogTitle>
          <AlertDialogDescription>
            Their other responsibilities stay as they are, and the history is kept.
          </AlertDialogDescription>
        </AlertDialogHeader>

        {preview.isLoading && (
          <p className="flex items-center gap-2 text-sm text-muted-foreground">
            <Loader2 className="h-4 w-4 animate-spin" /> Checking open work…
          </p>
        )}
        {preview.isError && <p role="alert" className="text-sm text-destructive">{errText(preview.error)}</p>}
        {preview.data && items.length === 0 && (
          <p className="text-sm text-muted-foreground">No open work is affected.</p>
        )}
        {items.length > 0 && (
          <div className="space-y-2">
            <p role={blocked ? 'alert' : undefined} className={`text-sm ${blocked ? 'text-destructive' : ''}`}>
              {blocked
                ? 'This cannot be ended yet. Nobody else can open and reassign the work marked below. Give another eligible officer or supervisor this responsibility first, or finish the work.'
                : 'Someone else can open and reassign all of this work. Nothing is reassigned automatically.'}
            </p>
            <ul className="max-h-56 space-y-1 overflow-auto rounded-md border p-2 text-sm">
              {items.map((i) => (
                <li key={`${i.work_type}:${i.record_id}`} className="flex flex-wrap items-center justify-between gap-2">
                  <span>{kindLabel(i.work_type)} {i.reference}</span>
                  <span className="flex gap-1">
                    {i.assigned && <Badge variant="secondary">Assigned to {person}</Badge>}
                    {!i.has_successor && <Badge variant="destructive">Nobody else</Badge>}
                  </span>
                </li>
              ))}
            </ul>
          </div>
        )}

        <AlertDialogFooter>
          <AlertDialogCancel>Cancel</AlertDialogCancel>
          <Button data-rbac="user_management.edit" variant="destructive" onClick={onConfirm} disabled={busy || !preview.data || blocked}>
            End responsibility
          </Button>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
