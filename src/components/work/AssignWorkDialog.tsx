import { useEffect, useState, type RefObject } from 'react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { useToast } from '@/hooks/use-toast';
import { useInternalOfficers } from '@/hooks/useCorrespondence';
import { useAssignSupervisoryWork, type SupervisoryWorkItem } from '@/hooks/useSupervisoryWork';
import { workAssignmentMessage } from '@/lib/workAssignmentMessages';
import { Loader2 } from 'lucide-react';

/**
 * Take, pass on or reassign one work item. The server command decides who may
 * do which (take unassigned work, pass on own work, or a supervisory right for
 * the rest) and records the change; this dialog only collects the choice.
 */
export function AssignWorkDialog({
  item, currentUserId, onClose, returnFocusTo,
}: { item: SupervisoryWorkItem | null; currentUserId: string | null; onClose: () => void; returnFocusTo?: RefObject<HTMLElement | null> }) {
  const { toast } = useToast();
  const assign = useAssignSupervisoryWork();
  const [search, setSearch] = useState('');
  const [officerId, setOfficerId] = useState('none');
  const [note, setNote] = useState('');
  const officers = useInternalOfficers(search);

  useEffect(() => { setSearch(''); setOfficerId('none'); setNote(''); }, [item?.work_key]);

  const mine = !!item && !!currentUserId && item.effective_owner_id === currentUserId;
  const noteMissing = officerId !== 'none' && officerId !== currentUserId && note.trim().length < 5;

  const run = (assignedTo: string) => {
    if (!item) return;
    assign.mutate(
      { workKey: item.work_key, assignedTo, note: note.trim() || null },
      {
        onSuccess: () => {
          toast({
            title: assignedTo === currentUserId ? 'Item taken' : 'Item assigned',
            description: assignedTo === currentUserId ? 'It now appears under My work.' : 'The new owner sees it under My work.',
          });
          onClose();
        },
        onError: (e) => toast({ title: 'Item was not assigned', description: workAssignmentMessage(e), variant: 'destructive' }),
      },
    );
  };

  return (
    <Dialog open={!!item} onOpenChange={(o) => { if (!o) onClose(); }}>
      <DialogContent
        onCloseAutoFocus={(e) => {
          // Give focus back to the row button that opened the dialog.
          const el = returnFocusTo?.current;
          if (el && el.isConnected) { e.preventDefault(); el.focus(); }
        }}
      >
        <DialogHeader>
          <DialogTitle>Assign work</DialogTitle>
          <DialogDescription>
            {item?.title || 'Untitled'}{item?.reference ? ` (${item.reference})` : ''}
          </DialogDescription>
        </DialogHeader>
        <div className="space-y-4">
          {!mine && currentUserId && (
            <Button data-rbac="supervisory_spine.assign" variant="outline" className="w-full" disabled={assign.isPending} onClick={() => run(currentUserId)}>
              Take this item myself
            </Button>
          )}
          <div className="space-y-2">
            <Label htmlFor="assign-work-search">Find a colleague</Label>
            <Input id="assign-work-search" value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Type a name" />
            <Label>Assign to</Label>
            <Select value={officerId} onValueChange={setOfficerId}>
              <SelectTrigger aria-label="Assign to"><SelectValue placeholder="Choose a colleague" /></SelectTrigger>
              <SelectContent>
                <SelectItem value="none">Choose a colleague</SelectItem>
                {(officers.data ?? []).filter((o) => o.id !== currentUserId).map((o) => (
                  <SelectItem key={o.id} value={o.id}>{o.full_name || o.email || 'Unnamed'}</SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>
          <div className="space-y-2">
            <Label htmlFor="assign-work-note">Note <span className="text-destructive">*</span></Label>
            <Textarea id="assign-work-note" rows={3} value={note} onChange={(e) => setNote(e.target.value)}
              aria-invalid={noteMissing} placeholder="Why the item is being passed on" />
            {noteMissing && <p className="text-xs text-destructive">Add a note of at least 5 characters.</p>}
          </div>
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button data-rbac="supervisory_spine.assign" disabled={officerId === 'none' || noteMissing || assign.isPending} onClick={() => run(officerId)}>
            {assign.isPending && <Loader2 className="h-4 w-4 mr-2 animate-spin" />}
            Assign
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
