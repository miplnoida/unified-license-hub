import { useRef, useState } from 'react';
import { Loader2, Trash2 } from 'lucide-react';
import { toast } from 'sonner';
import { Button } from '@/components/ui/button';
import { confirmFileRemoval } from '@/lib/confirmRowRemoval';
import { cn } from '@/lib/utils';

/** Only editable screens supply this control; the caller keeps its existing write authority. */
export function RemoveFileButton({ name, onRemove, disabled = false, className }: {
  name: string;
  onRemove: () => void | Promise<void>;
  disabled?: boolean;
  className?: string;
}) {
  const [busy, setBusy] = useState(false);
  const pending = useRef(false);
  const remove = async () => {
    if (disabled || pending.current) return;
    pending.current = true;
    setBusy(true);
    try {
      if (await confirmFileRemoval(name)) await onRemove();
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'The document could not be removed. Please try again.');
    } finally {
      pending.current = false;
      setBusy(false);
    }
  };
  return (
    <Button type="button" variant="ghost" size="icon"
      className={cn('h-8 w-8 shrink-0 text-destructive hover:text-destructive hover:bg-destructive/10', className)}
      title="Remove document" aria-label={`Remove ${name}`} aria-busy={busy}
      disabled={disabled || busy} onClick={() => void remove()}>
      {busy ? <Loader2 className="h-4 w-4 animate-spin" /> : <Trash2 className="h-4 w-4" />}
    </Button>
  );
}