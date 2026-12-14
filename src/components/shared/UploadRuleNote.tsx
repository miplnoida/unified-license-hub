import { useEffect } from 'react';
import { cn } from '@/lib/utils';
import { reportUploadError, uploadFormatHint, uploadSizeHint, useUploadError, type UploadKind, type UploadRule } from '@/lib/uploadRules';

/**
 * Shown below every upload field: the formats the field accepts and, when a
 * chosen or dropped file was refused, the reason. `field` is the key the
 * screen passes to the upload check.
 */
export function UploadRuleNote({ field, rule = 'any', className, hideHint = false, maxSizeMB }: {
  field: string; rule?: UploadKind | UploadRule; className?: string; hideHint?: boolean;
  /** The size limit this field's own check enforces; shown next to the formats. */
  maxSizeMB?: number | null;
}) {
  const error = useUploadError(field);
  // A refusal belongs to the visit: leaving the screen clears it.
  useEffect(() => () => reportUploadError(field, null), [field]);
  return (
    <div className={cn('mt-1 space-y-0.5 text-left', className)} data-upload-field={field}>
      {!hideHint && <p className="text-xs text-muted-foreground">{uploadFormatHint(rule)}</p>}
      {!hideHint && uploadSizeHint(maxSizeMB) && <p className="text-xs text-muted-foreground">{uploadSizeHint(maxSizeMB)}</p>}
      {error && <p role="alert" className="text-xs font-medium text-destructive">{error}</p>}
    </div>
  );
}
