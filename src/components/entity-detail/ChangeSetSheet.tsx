/**
 * Read-only detail of one change set: its supporting documents, any ownership
 * conflict the server reports, and each item's current and proposed value.
 */
import { Loader2 } from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { FileReviewActions } from '@/components/shared/FileReviewActions';
import { Sheet, SheetContent, SheetDescription, SheetHeader, SheetTitle } from '@/components/ui/sheet';
import { useChangeSetItems, useChangeSetReviewInfo } from '@/hooks/useWaveB';
import { changeValueText, loadChangeEvidence } from '@/lib/entityChangeProposal';

export function ChangeSetSheet({ id, onClose }: { id: string | null; onClose: () => void }) {
  const { data: items = [], isLoading } = useChangeSetItems(id);
  const { data: info } = useChangeSetReviewInfo(id);
  return (
    <Sheet open={!!id} onOpenChange={(o) => !o && onClose()}>
      <SheetContent className="w-full overflow-y-auto sm:max-w-xl">
        <SheetHeader>
          <SheetTitle>Change set items</SheetTitle>
          <SheetDescription>Field-level before/after for this structural change.</SheetDescription>
        </SheetHeader>
        {isLoading && <div className="py-10 text-center"><Loader2 className="inline h-5 w-5 animate-spin" /></div>}
        <div className="mt-4 space-y-3 text-sm">
          {(info?.conflicts?.length ?? 0) > 0 && (
            <div role="alert" className="rounded border border-destructive/50 bg-destructive/5 p-3">
              <p className="font-medium text-destructive">Ownership conflict</p>
              <ul className="mt-1 list-disc pl-5 text-xs">
                {info!.conflicts.map((c) => <li key={c}>{c.charAt(0).toUpperCase() + c.slice(1)}.</li>)}
              </ul>
              <p className="mt-1 text-xs text-muted-foreground">This change cannot be applied while the conflict remains.</p>
            </div>
          )}
          <div className="rounded border p-3">
            <p className="font-medium">Supporting documents</p>
            {(info?.evidence?.length ?? 0) === 0
              ? <p className="mt-1 text-xs text-muted-foreground">No supporting document attached.</p>
              : (
                <ul className="mt-1 space-y-1">
                  {info!.evidence.map((e) => (
                    <li key={e.id} className="flex items-center gap-1">
                      <FileReviewActions file={{ name: e.file_name, path: e.path }} load={() => loadChangeEvidence(e.path)} />
                    </li>
                  ))}
                </ul>
              )}
          </div>
          {!isLoading && items.length === 0 && <p className="text-muted-foreground">No items recorded on this change set.</p>}
          {items.map((i) => (
            <div key={i.id} className="rounded border p-3">
              <div className="flex items-center justify-between">
                <span className="font-medium">{i.change_type} · {i.operation}</span>
                <Badge variant="outline" className="text-xs">{i.apply_status || 'pending'}</Badge>
              </div>
              {i.concept_name && <p className="mt-1 text-xs text-muted-foreground">{i.concept_name}</p>}
              <div className="mt-2 grid gap-2 sm:grid-cols-2">
                <div>
                  <p className="text-xs text-muted-foreground">Current</p>
                  <p className="whitespace-pre-wrap break-words rounded bg-muted p-2 text-xs">{changeValueText(i.current_value)}</p>
                </div>
                <div>
                  <p className="text-xs text-muted-foreground">Proposed</p>
                  <p className="whitespace-pre-wrap break-words rounded bg-muted p-2 text-xs">{changeValueText(i.proposed_value)}</p>
                </div>
              </div>
              {i.apply_error && <p className="mt-2 text-xs text-destructive">{i.apply_error}</p>}
            </div>
          ))}
        </div>
      </SheetContent>
    </Sheet>
  );
}
